import AppKit

/// The app that was in front when a copy was noticed: where the copy most likely came from. macOS doesn't say which
/// app wrote to the pasteboard, so this is the best public signal.
nonisolated struct ClipboardSource: Equatable, Hashable, Sendable {
    var bundleID: String?
    /// The app's name as macOS gives it. Never translated.
    var name: String?

    /// The frontmost app right now.
    @MainActor static func frontmost(workspace: NSWorkspace = .shared) -> ClipboardSource {
        let app = workspace.frontmostApplication
        return ClipboardSource(bundleID: app?.bundleIdentifier, name: app?.localizedName)
    }
}
