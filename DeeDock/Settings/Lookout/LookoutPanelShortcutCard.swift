import SwiftUI

/// "Open Lookout with": a menu of the panel's shortcut presets and Off (DEE-174). Choosing one releases the old
/// combination and registers the new one right away (`LookoutPanelCoordinator.configureShortcut`). When another app
/// holds the chosen combination, a line under the menu names it.
struct LookoutPanelShortcutCard: View {
    let clipboard: LookoutClipboard
    /// DOKK holds the chosen combination; false while another app holds it.
    var isAvailable = true

    var body: some View {
        let settings = clipboard.settings
        SettingsCard {
            SettingsMenuRow(title: .lookoutPanelShortcutTitle, subtitle: .lookoutPanelShortcutDetail,
                            selection: Binding(get: { settings.panelShortcutEnabled ? settings.panelShortcut : nil },
                                               set: { clipboard.setPanelShortcut($0) })) {
                ForEach(LookoutPanelShortcutPreset.allCases) { preset in
                    Text(verbatim: preset.displayText).tag(Optional(preset))
                }
                Divider()
                Text(.lookoutPanelShortcutOff).tag(LookoutPanelShortcutPreset?.none)
            }
            if settings.panelShortcutEnabled, !isAvailable {
                SettingsStatusRow(symbol: "exclamationmark.triangle.fill", tint: .orange,
                                  message: Text(.lookoutPanelShortcutConflict(settings.panelShortcut.displayText)))
            }
        }
    }
}

#if DEBUG
#Preview("Shortcut · default") {
    LookoutPanelShortcutCard(clipboard: .preview())
        .padding()
        .frame(width: 640)
}

#Preview("Shortcut · held by another app, German") {
    var settings = ClipboardSettings()
    settings.panelShortcut = .optionSpace
    return LookoutPanelShortcutCard(clipboard: .preview(settings: settings), isAvailable: false)
        .padding()
        .frame(width: 640)
        .environment(\.locale, Locale(identifier: "de"))
}
#endif
