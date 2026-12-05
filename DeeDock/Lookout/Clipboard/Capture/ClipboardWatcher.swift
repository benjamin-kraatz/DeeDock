import AppKit

/// Notices pasteboard changes by comparing `changeCount`, and says which app each change belongs to.
///
/// AppKit has no public change notification for `NSPasteboard`, so this is Clipboard's one polling timer.
/// `changeCount` is metadata: comparing it reads nothing that was copied. The timer exists only while capture runs (on
/// and not paused), fires every `ClipboardLimits.pollInterval` with half of that as tolerance, and is invalidated in
/// `stop()`, which the owner calls when capture pauses, turns off, or the app quits.
///
/// Attribution: macOS doesn't say which app wrote to the pasteboard, so a change belongs to the app that was in front
/// when it was made. Reading the app in front when the timer fires isn't enough: copy in Keychain Access, press ⌘Tab
/// within the interval, and the copy would be credited to the next app, past the exclude list. So the watcher also
/// observes app activations while it runs and checks the pasteboard at each one *before* moving on, crediting what
/// changed to the app that was in front until then (`owner`). Several changes within one owner's stretch all belong
/// to it (some apps clear and write the pasteboard separately, which counts twice); only the latest contents are
/// read. When ownership can't be told (the app in front changed before its activation arrived, or no app was known),
/// the change is reported `.unclear` and never read.
///
/// Main actor: the timer is scheduled on the main run loop (in `.common` modes, so it keeps firing while a menu
/// tracks), the activation observer delivers on the main queue, and `changed` is called there. Both exist exactly
/// from `start()` to `stop()`.
@MainActor
final class ClipboardWatcher {
    /// A noticed change and who it belongs to.
    nonisolated enum Change: Equatable, Sendable {
        /// One change, made while `source` was in front.
        case copied(ClipboardSource)
        /// Which app made the change can't be told; skipped without reading it.
        case unclear
    }

    private let pasteboard: NSPasteboard
    private let workspace: NSWorkspace
    private var timer: Timer?
    private var activationObserver: NSObjectProtocol?
    private var lastChangeCount = 0
    /// The app in front as of the last check: the app a change noticed now was made in. Nil when unknown.
    private var owner: NSRunningApplication?
    /// Called once per observed change.
    var changed: ((Change) -> Void)?

    init(pasteboard: NSPasteboard, workspace: NSWorkspace = .shared) {
        self.pasteboard = pasteboard
        self.workspace = workspace
    }

    var isRunning: Bool { timer != nil }

    /// Starts from the current change count, so what is on the pasteboard already (copied before capture started, or
    /// while it was paused) is never kept.
    func start() {
        guard timer == nil else { return }
        lastChangeCount = pasteboard.changeCount
        owner = workspace.frontmostApplication
        let timer = Timer(timeInterval: ClipboardLimits.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = ClipboardLimits.pollInterval / 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        activationObserver = workspace.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.applicationDidActivate(app) }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if let activationObserver { workspace.notificationCenter.removeObserver(activationObserver) }
        activationObserver = nil
        owner = nil
    }

    /// Marks the current contents as seen, so DOKK's own writes (a clip copied back from the panel) aren't kept again.
    /// Call it right after writing.
    func acknowledgeCurrentChange() {
        lastChangeCount = pasteboard.changeCount
    }

    /// The timer: a change since the last check belongs to the app in front, if it was in front at the last check
    /// too. If the app in front changed without its activation having arrived yet, either app could have copied.
    private func poll() {
        let front = workspace.frontmostApplication
        let stillInFront = owner != nil && owner?.processIdentifier == front?.processIdentifier
        check(owner: stillInFront ? front : nil)
        owner = front
    }

    /// Another app came to the front: what changed until now was made in the app that was in front before, so the
    /// pasteboard is checked first and the new app becomes the owner only afterwards.
    private func applicationDidActivate(_ app: NSRunningApplication?) {
        guard timer != nil else { return }
        check(owner: owner)
        owner = app ?? workspace.frontmostApplication
    }

    private func check(owner: NSRunningApplication?) {
        let count = pasteboard.changeCount
        let delta = count - lastChangeCount
        guard delta != 0 else { return }
        lastChangeCount = count
        changed?(Self.attribute(changes: delta, owner: owner.map(ClipboardSource.init(app:))))
    }

    /// Who `changes` pasteboard changes since the last check belong to, given the app that was in front through all
    /// of them (nil when that can't be told). Without a known owner the change is `.unclear`, because guessing could
    /// credit a copy from an excluded app to another one.
    nonisolated static func attribute(changes: Int, owner: ClipboardSource?) -> Change {
        guard changes > 0, let owner else { return .unclear }
        return .copied(owner)
    }

    isolated deinit {
        timer?.invalidate()
        if let activationObserver { workspace.notificationCenter.removeObserver(activationObserver) }
    }
}
