import AppKit
import Observation
import OSLog
import QuartzCore

/// Measures how the Lookout panel feels while it's open, and logs one summary line when it closes.
///
/// What it measures, per panel session:
/// - **Open:** from the shortcut or menu item to the first frame on screen.
/// - **Typing:** from each change of the words or the chip to the next frame, which is how late the field and the list
///   react; and how long each search (names, Lookout, similar, clips) takes to publish after it.
/// - **List churn:** how many times the list's rows changed for one query, as results arrive one search after another.
/// - **Frames:** a display link runs while the panel is open; a gap between two callbacks longer than a frame means
///   the main thread was busy, so frames were dropped. Gaps of 50 ms or more count as stalls.
/// - **Redraws:** how often the root, the list, the sections, the rows and the preview evaluated their bodies.
/// - **Stall causes:** what happened last before each stall (the panel opening or closing, a change of the words,
///   a search publishing, the list changing, the selection moving, the answer card changing: `answer.reading`,
///   `answer.streaming`, `answer.answered`), so the summary says which of them is slow.
///
/// The summary is a `notice` in the unified log (subsystem: the app's bundle ID, category `LookoutPanel`), so it's
/// kept and can be read after the fact:
/// `log show --last 1h --style compact --predicate 'category == "LookoutPanel"'`. The open, typing and stall moments
/// are also signposts for Instruments. Nothing typed, found or copied is logged: only counts and durations.
///
/// Main actor. A session runs from `sessionWillOpen` to `sessionDidEnd`; the display link and the result watchers
/// exist only during it. Previews never start one, so `countBody` does nothing there.
@MainActor
final class LookoutPanelPerf {
    /// Which body evaluation `countBody` counts.
    enum Body: String, CaseIterable {
        case root, list, section, row, preview
    }

    /// A search whose results the panel lists.
    enum Source: String, CaseIterable {
        case names, meaning, similar, clips
    }

    nonisolated static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DOKK", category: "LookoutPanel")
    nonisolated static let signposter = OSSignposter(logger: logger)

    /// A gap between frames at least this long is a stall someone notices.
    nonisolated static let stallThreshold: CFTimeInterval = 0.05

    /// The session in progress, for `countBody`.
    private static weak var active: LookoutPanelPerf?

    private var session: Session?
    private var displayLink: CADisplayLink?
    private var ticker: FrameTicker?
    /// Bumped by each session, so a watcher armed in an earlier one never re-arms in this one.
    private var watchToken = 0

    private struct Session {
        let source: String
        let firstOpen: Bool
        let openedAt: CFTimeInterval
        var openSignpost: OSSignpostIntervalState?
        var firstFrame: CFTimeInterval?
        var lastTick: CFTimeInterval?
        var frames = 0
        var droppedFrames = 0
        var stalls: [CFTimeInterval] = []
        /// Changes of the words or the chip.
        var queries = 0
        /// When the latest change happened, while its next frame hasn't come yet.
        var pendingChange: (at: CFTimeInterval, signpost: OSSignpostIntervalState)?
        var changeToFrame: [CFTimeInterval] = []
        /// When the latest change happened, for the searches' latencies.
        var queryAt: CFTimeInterval?
        var arrived: Set<Source> = []
        var firstResults: [Source: [CFTimeInterval]] = [:]
        var listUpdates = 0
        var listUpdatesPerQuery: [Int] = []
        var bodies: [Body: Int] = [:]
        /// The latest thing that happened, for blaming the next stall.
        var lastEvent: String?
        var stallCauses: [String: Int] = [:]
    }

    // MARK: Session

    /// The panel is about to open. `firstOpen` is true when its window and views are made now rather than ready.
    func sessionWillOpen(source: String, firstOpen: Bool) {
        endDisplayLink()
        let now = CACurrentMediaTime()
        let id = Self.signposter.makeSignpostID()
        var session = Session(source: source, firstOpen: firstOpen, openedAt: now)
        session.openSignpost = Self.signposter.beginInterval("Open", id: id)
        session.lastEvent = "open"
        self.session = session
        Self.active = self
    }

    /// The panel is on screen: frames are watched on `view`'s display, and the searches of `model` as they publish.
    func sessionDidShow(in view: NSView, model: LookoutPanelModel) {
        guard session != nil else { return }
        let ticker = FrameTicker { [weak self] link in self?.tick(link) }
        let link = view.displayLink(target: ticker, selector: #selector(FrameTicker.tick(_:)))
        link.add(to: .main, forMode: .common)
        self.ticker = ticker
        displayLink = link
        watchToken += 1
        let token = watchToken
        watch(.names, token: token) { _ = model.nameSearch.results }
        watch(.meaning, token: token) { _ = model.meaningSearch.results }
        watch(.similar, token: token) { _ = model.similarSearch.results }
        watch(.clips, token: token) { _ = model.clipResults }
    }

    /// The panel closed: logs the summary and stops watching.
    func sessionDidEnd() {
        endDisplayLink()
        watchToken += 1
        guard var session else { return }
        self.session = nil
        if Self.active === self { Self.active = nil }
        if let state = session.openSignpost { Self.signposter.endInterval("Open", state) }
        if let pending = session.pendingChange { Self.signposter.endInterval("Change", pending.signpost) }
        closeQuery(&session)
        Self.logger.notice("\(Self.summary(session, endedAt: CACurrentMediaTime()), privacy: .public)")
    }

    // MARK: Events

    /// The words or the chip changed.
    func queryDidChange() {
        guard var session else { return }
        let now = CACurrentMediaTime()
        closeQuery(&session)
        session.queries += 1
        session.queryAt = now
        session.arrived = []
        session.lastEvent = "typing"
        if session.pendingChange == nil {
            let id = Self.signposter.makeSignpostID()
            session.pendingChange = (now, Self.signposter.beginInterval("Change", id: id))
        }
        self.session = session
    }

    /// The list's rows changed (`LookoutPanelResultList`).
    func listDidChange() {
        session?.listUpdates += 1
        note("list")
    }

    /// Something happened that the next stall may be blamed on: "selection", "close".
    func note(_ event: String) {
        session?.lastEvent = event
    }

    /// Counts a body evaluation of the open panel's views. Does nothing while no session runs.
    static func countBody(_ body: Body) {
        active?.session?.bodies[body, default: 0] += 1
    }

    // MARK: Frames

    private func tick(_ link: CADisplayLink) {
        guard var session else { return }
        let now = CACurrentMediaTime()
        if session.firstFrame == nil {
            session.firstFrame = now
            if let state = session.openSignpost { Self.signposter.endInterval("Open", state) }
            session.openSignpost = nil
        }
        if let last = session.lastTick {
            let gap = now - last
            let period = link.duration > 0 ? link.duration : 1.0 / 60
            session.frames += 1
            session.droppedFrames += max(0, Int((gap / period).rounded()) - 1)
            if gap >= Self.stallThreshold {
                session.stalls.append(gap)
                session.stallCauses[session.lastEvent ?? "idle", default: 0] += 1
                Self.signposter.emitEvent("Stall", "\(Int(gap * 1000)) ms")
            }
        }
        session.lastTick = now
        // A stall from here on is blamed on whatever happens next, not on what came before this frame.
        session.lastEvent = nil
        if let pending = session.pendingChange {
            session.changeToFrame.append(now - pending.at)
            Self.signposter.endInterval("Change", pending.signpost)
            session.pendingChange = nil
        }
        self.session = session
    }

    private func endDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
        ticker = nil
    }

    // MARK: Results

    /// Watches one search's results; each change records how long after the query it came, then watches again.
    private func watch(_ source: Source, token: Int, read: @escaping @MainActor @Sendable () -> Void) {
        withObservationTracking { read() } onChange: { [weak self] in
            let at = CACurrentMediaTime()
            Task { @MainActor [weak self] in
                guard let self, watchToken == token, session != nil else { return }
                resultsDidPublish(source, at: at)
                watch(source, token: token, read: read)
            }
        }
    }

    private func resultsDidPublish(_ source: Source, at: CFTimeInterval) {
        guard var session else { return }
        session.lastEvent = "results." + source.rawValue
        self.session = session
        // A search that published for an earlier change, after a newer one started, isn't this change's result.
        guard let queryAt = session.queryAt, at >= queryAt, !session.arrived.contains(source) else { return }
        session.arrived.insert(source)
        session.firstResults[source, default: []].append(at - queryAt)
        Self.signposter.emitEvent("Results", "\(source.rawValue, privacy: .public)")
        self.session = session
    }

    private func closeQuery(_ session: inout Session) {
        guard session.queryAt != nil else { return }
        session.listUpdatesPerQuery.append(session.listUpdates)
        session.listUpdates = 0
    }

    // MARK: Summary

    /// One line: "Lookout panel: hotkey, first open no; first frame 41 ms; 9 changes → frame median 8 ms …".
    private static func summary(_ session: Session, endedAt: CFTimeInterval) -> String {
        var parts: [String] = []
        let firstFrame = session.firstFrame.map { ms($0 - session.openedAt) } ?? "none"
        parts.append("opened by \(session.source), first open \(session.firstOpen ? "yes" : "no"), "
            + "first frame \(firstFrame), lasted \(String(format: "%.1f", endedAt - session.openedAt)) s")
        parts.append("\(session.queries) changes, change→frame \(spread(session.changeToFrame))")
        let searches = Source.allCases.compactMap { source -> String? in
            guard let values = session.firstResults[source], !values.isEmpty else { return nil }
            return "\(source.rawValue) median \(ms(percentile(values, 0.5))) max \(ms(values.max() ?? 0))"
        }
        if !searches.isEmpty { parts.append("results after a change: " + searches.joined(separator: ", ")) }
        if !session.listUpdatesPerQuery.isEmpty {
            let updates = session.listUpdatesPerQuery.map(Double.init)
            parts.append("list updates per change median \(Int(percentile(updates, 0.5))) "
                + "max \(Int(updates.max() ?? 0))")
        }
        let stallTotal = session.stalls.reduce(0, +)
        parts.append("\(session.frames) frames, \(session.droppedFrames) dropped, \(session.stalls.count) stalls ≥ 50 ms"
            + (session.stalls.isEmpty ? "" : " (longest \(ms(session.stalls.max() ?? 0)), total \(ms(stallTotal)), after "
                + session.stallCauses.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }
                    .joined(separator: ", ") + ")"))
        parts.append("bodies " + Body.allCases.map { "\($0.rawValue) \(session.bodies[$0, default: 0])" }
            .joined(separator: ", "))
        return "Lookout panel: " + parts.joined(separator: "; ")
    }

    private static func spread(_ values: [CFTimeInterval]) -> String {
        guard !values.isEmpty else { return "none" }
        return "median \(ms(percentile(values, 0.5))) p95 \(ms(percentile(values, 0.95))) max \(ms(values.max() ?? 0))"
    }

    private static func percentile(_ values: [Double], _ p: Double) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        return sorted[Int((p * Double(sorted.count - 1)).rounded())]
    }

    private static func ms(_ seconds: CFTimeInterval) -> String { "\(Int((seconds * 1000).rounded())) ms" }
}

/// The display link's target: CADisplayLink calls an Objective-C selector and keeps its target alive, so the target
/// is this small object rather than `LookoutPanelPerf`.
private final class FrameTicker: NSObject {
    private let onTick: (CADisplayLink) -> Void

    init(onTick: @escaping (CADisplayLink) -> Void) {
        self.onTick = onTick
    }

    @objc func tick(_ link: CADisplayLink) { onTick(link) }
}
