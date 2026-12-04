import AppKit

/// Conversions from AppKit screen coordinates to a fireworks panel's SwiftUI space.
///
/// AppKit's global space has y up, its origin at the main display's lower-left corner, and
/// negative x or y for displays left of or below it. The panel covers exactly one display frame
/// and its SwiftUI content runs from that frame's top-left corner with y down. Both inputs are in
/// the same global space, so subtracting the frame's left and top edges works for any arrangement.
nonisolated enum DockFireworksSpace {
    /// `point` (AppKit screen coordinates) as a point in the panel covering `frame`.
    static func local(_ point: CGPoint, in frame: CGRect) -> CGPoint {
        CGPoint(x: point.x - frame.minX, y: frame.maxY - point.y)
    }

    /// `rect` (AppKit screen coordinates) as a rect in the panel covering `frame`.
    static func local(_ rect: CGRect, in frame: CGRect) -> CGRect {
        CGRect(x: rect.minX - frame.minX, y: frame.maxY - rect.maxY, width: rect.width, height: rect.height)
    }
}

/// DOKK Holidays' New Year fireworks: launch rockets on 31 Dec and 1 Jan and the midnight
/// countdown on 31 Dec, each over the display of the dock they come from.
///
/// One ``DockFireworksPanel`` per display, made on the first launch that needs it and ordered out
/// and released once its last spark dies, so nothing stays on screen or runs frames between
/// launches. The docks decide where Holidays show (``DockPanelController/showsHolidays``).
///
/// The countdown is armed only on 30 and 31 Dec while some dock shows Holidays: one task that
/// sleeps until 23:59:50. ``rearm(force:)`` keeps it current; wake and clock or day changes
/// force a new one, because a sleeping task measures elapsed time, not the wall clock.
@MainActor
final class DockFireworksController {
    /// The docks to fire from. Set by the coordinator.
    var docks: () -> [DockPanelController] = { [] }

    private struct Stage {
        /// The display frame the panel covers, in AppKit screen coordinates.
        var frame: CGRect
        var panel: DockFireworksPanel
        var scene: DockFireworksScene
    }

    private var stages: [Stage] = []
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var running = false
    /// Sleeps until the countdown starts. Nil while nothing is armed.
    private var countdownTask: Task<Void, Never>?
    /// The countdown start the task is armed for.
    private var armedStart: Date?
    /// The last countdown start that ran, so a re-arm during or after it does not run it twice.
    private var ranStart: Date?

    /// Starts watching for wake and clock or day changes, which move the countdown's timer.
    func start() {
        guard !running else { return }
        running = true
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.didWakeNotification)
        observe(.default, .NSSystemClockDidChange)
        observe(.default, .NSCalendarDayChanged)
        rearm(force: true)
    }

    /// Cancels the countdown timer, removes the observers, and takes every panel down.
    func stop() {
        running = false
        cancelCountdown()
        observers.forEach { $0.0.removeObserver($0.1) }
        observers.removeAll()
        stages.forEach { $0.panel.discard() }
        stages.removeAll()
    }

    // MARK: Launches

    /// An app began launching from DOKK. Every dock notes it, which pulses its Lichterkette; on a
    /// fireworks day, each dock with a visible tile for the app fires a rocket from it, or a soft
    /// glow with Reduce Motion on.
    /// - Parameter appID: The launched app's identity, ``ApplicationReference/id``.
    func launchBegan(appID: String) {
        guard running else { return }
        let fireworks = DockHolidayCalendar.effects(on: Date()).fireworks
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let amount: CGFloat = ProcessInfo.processInfo.isLowPowerModeEnabled ? 0.5 : 1
        var fired = false
        for dock in docks() {
            // Every dock hears about the launch, fireworks day or not.
            guard let source = dock.noteHolidayLaunch(appID: appID), fireworks,
                  let frame = dock.holidayScreenFrame else { continue }
            let point = DockFireworksSpace.local(source.point, in: frame)
            stage(for: frame) { field in
                if reduceMotion {
                    // The source is the icon's top; the glow sits on the icon itself.
                    field.bloom(at: CGPoint(x: point.x, y: point.y + 22), tint: source.tint)
                    fired = true
                } else if field.fire(from: point, tint: source.tint, amount: amount) {
                    fired = true
                }
            }
        }
        if fired { Analytics.count(.holidayFirework) }
    }

    // MARK: Countdown

    /// Arms, keeps, or cancels the midnight countdown timer.
    ///
    /// Armed while some dock shows Holidays, it is 30 or 31 Dec, and this year's countdown has
    /// neither run nor ended. Starting late (after a wake at 23:59:55, say) joins the countdown
    /// at the right second. Cheap to call often: an armed timer for the same start is kept unless
    /// `force` is true.
    /// - Parameter force: Replaces an armed timer, for when the wall clock may have moved.
    func rearm(force: Bool = false) {
        guard running else { return }
        let now = Date()
        let calendar = DockHolidayCalendar.localGregorian
        let day = calendar.dateComponents([.month, .day], from: now)
        guard day.month == 12, let dayOfMonth = day.day, dayOfMonth >= 30,
              let window = DockHolidayCalendar.countdown(forYearOf: now, calendar: calendar),
              now < window.midnight, ranStart != window.start,
              docks().contains(where: \.showsHolidays)
        else { cancelCountdown(); return }
        if !force, armedStart == window.start, countdownTask != nil { return }
        cancelCountdown()
        armedStart = window.start
        let delay = window.start.timeIntervalSince(now)
        countdownTask = Task { [weak self] in
            if delay > 0 {
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            }
            self?.beginCountdown()
        }
    }

    private func cancelCountdown() {
        countdownTask?.cancel()
        countdownTask = nil
        armedStart = nil
    }

    /// Starts the countdown on every dock that shows Holidays, offset by however late it starts.
    private func beginCountdown() {
        countdownTask = nil
        armedStart = nil
        let now = Date()
        guard running, let window = DockHolidayCalendar.countdown(forYearOf: now), now < window.midnight,
              DockHolidayCalendar.effects(on: now).countdown else { rearm(force: true); return }
        // Woken early: the wall clock was set back while the task slept.
        guard now.timeIntervalSince(window.start) > -0.25 else { rearm(force: true); return }
        ranStart = window.start
        let elapsed = CGFloat(max(0, now.timeIntervalSince(window.start)))
        let motion = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let amount: CGFloat = ProcessInfo.processInfo.isLowPowerModeEnabled ? 0.5 : 1
        let year = String(DockHolidayCalendar.localGregorian.component(.year, from: window.midnight))
        let yearPoints = motion ? DockFireworksYearGlyphs.points(for: year) : []
        for dock in docks() {
            guard let sources = dock.holidayCountdownSources(), let frame = dock.holidayScreenFrame else { continue }
            let tiles = sources.tiles.map {
                DockFireworksField.Source(point: DockFireworksSpace.local($0.point, in: frame), tint: $0.tint)
            }
            stage(for: frame) { field in
                field.startCountdown(glass: DockFireworksSpace.local(sources.glass, in: frame), tiles: tiles,
                                     yearPoints: yearPoints, elapsed: elapsed, motion: motion, amount: amount)
            }
        }
    }

    // MARK: Panels

    /// Applies `change` to the field over `frame`, making and showing its panel if needed.
    private func stage(for frame: CGRect, _ change: (inout DockFireworksField) -> Void) {
        let stage: Stage
        if let existing = stages.first(where: { $0.frame == frame }) {
            stage = existing
        } else {
            let scene = DockFireworksScene(size: frame.size, seed: UInt64.random(in: 1...UInt64.max))
            stage = Stage(frame: frame, panel: DockFireworksPanel(frame: frame, scene: scene), scene: scene)
            // A display that changed frame gets a new panel; the old one finishes and goes.
            scene.becameIdle = { [weak self, weak scene] in
                guard let self, let scene else { return }
                guard let index = stages.firstIndex(where: { $0.scene === scene }) else { return }
                stages.remove(at: index).panel.discard()
            }
            stages.append(stage)
        }
        stage.scene.update(change)
        if !stage.panel.isVisible { stage.panel.orderFrontRegardless() }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rearm(force: true) }
        }
        observers.append((center, token))
    }
}
