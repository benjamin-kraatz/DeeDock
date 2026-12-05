import AppKit

/// Notices pasteboard changes by comparing `changeCount`.
///
/// AppKit has no public change notification for `NSPasteboard`, so this is Clipboard's one polling timer.
/// `changeCount` is metadata: comparing it reads nothing that was copied. The timer exists only while capture runs (on
/// and not paused), fires every `ClipboardLimits.pollInterval` with half of that as tolerance, and is invalidated in
/// `stop()`, which the owner calls when capture pauses, turns off, or the app quits.
///
/// Main actor: the timer is scheduled on the main run loop (in `.common` modes, so it keeps firing while a menu
/// tracks) and `changed` is called there.
@MainActor
final class ClipboardWatcher {
    private let pasteboard: NSPasteboard
    private var timer: Timer?
    private var lastChangeCount = 0
    /// Called once per observed change.
    var changed: (() -> Void)?

    init(pasteboard: NSPasteboard) {
        self.pasteboard = pasteboard
    }

    var isRunning: Bool { timer != nil }

    /// Starts from the current change count, so what is on the pasteboard already (copied before capture started, or
    /// while it was paused) is never kept.
    func start() {
        guard timer == nil else { return }
        lastChangeCount = pasteboard.changeCount
        let timer = Timer(timeInterval: ClipboardLimits.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = ClipboardLimits.pollInterval / 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Marks the current contents as seen, so DOKK's own writes (a clip copied back from the panel) aren't kept again.
    /// Call it right after writing.
    func acknowledgeCurrentChange() {
        lastChangeCount = pasteboard.changeCount
    }

    private func poll() {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        changed?()
    }

    isolated deinit {
        timer?.invalidate()
    }
}
