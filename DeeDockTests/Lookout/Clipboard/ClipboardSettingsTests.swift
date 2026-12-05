import Foundation
import Testing
@testable import DeeDock

/// Clipboard settings saved before the panel's shortcut could be chosen.
struct ClipboardSettingsTests {
    @Test("Settings saved without a shortcut choice keep the switch and open Lookout with ⌥⇧⌘L")
    func missingShortcutDecodesToDefault() throws {
        let saved = Data(#"{"isEnabled":true,"panelShortcutEnabled":false}"#.utf8)
        let settings = try JSONDecoder().decode(ClipboardSettings.self, from: saved)

        #expect(settings.isEnabled)
        #expect(!settings.panelShortcutEnabled)
        #expect(settings.panelShortcut == .optionShiftCommandL)
        #expect(settings.panelShortcut.displayText == "⌥⇧⌘L")
    }
}
