import AppKit

/// The app that was in front when a copy was made (`ClipboardWatcher` tracks it): where the copy most likely came
/// from. macOS doesn't say which app wrote to the pasteboard, so this is the best public signal.
nonisolated struct ClipboardSource: Equatable, Hashable, Sendable {
    var bundleID: String?
    /// The app's name as macOS gives it. Never translated.
    var name: String?

    init(bundleID: String?, name: String?) {
        self.bundleID = bundleID
        self.name = name
    }

    /// `app` as a source: its bundle identifier and its name as macOS gives it.
    @MainActor init(app: NSRunningApplication) {
        self.init(bundleID: app.bundleIdentifier, name: app.localizedName)
    }
}
