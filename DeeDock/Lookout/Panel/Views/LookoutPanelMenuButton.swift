import SwiftUI

/// "Open Lookout" in the menu bar menu: opens the Lookout panel on the display with the pointer, as the shortcut does.
/// Always listed, since the panel searches files even with Clipboard off.
///
/// Like `HarborMenuButton`, it shows the shortcut as the item's key equivalent only while DOKK holds it, so the hint
/// never names a combination another app answers. The key equivalent is display only: a menu bar menu answers it just
/// while the menu is open, and the Carbon hot key (`LookoutPanelShortcut`) does the work.
struct LookoutPanelMenuButton: View {
    let panel: LookoutPanelCoordinator

    var body: some View {
        let settings = panel.model.clipboard.settings
        if settings.panelShortcutEnabled, panel.shortcutAvailable {
            button.keyboardShortcut(settings.panelShortcut.keyboardShortcut)
        } else {
            button
        }
    }

    private var button: some View {
        Button(.lookoutPanelMenuOpen) { panel.open(source: .menuBar) }
    }
}
