import AppKit
import UniformTypeIdentifiers

/// Picks an app for "Don't keep copies from" with an open panel on /Applications. One panel at a time: asking again
/// while it's open brings it forward and returns nil.
@MainActor
final class ClipboardAppPicker {
    private var panel: NSOpenPanel?

    /// The app the person chose, or nil when they cancelled.
    func chooseApp() async -> URL? {
        if let panel {
            NSApp.activate()
            panel.makeKeyAndOrderFront(nil)
            return nil
        }
        let panel = NSOpenPanel()
        panel.title = String(localized: .lookoutClipboardAppPickerTitle)
        panel.prompt = String(localized: .lookoutClipboardAppPickerPrompt)
        panel.allowedContentTypes = [.application]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = false
        panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        self.panel = panel
        NSApp.activate()
        let response = await withCheckedContinuation { continuation in
            panel.begin { continuation.resume(returning: $0) }
        }
        self.panel = nil
        return response == .OK ? panel.url : nil
    }
}
