import SwiftUI

/// Settings → General → Tile Menus: whether dock tiles' right-click menus group their items.
///
/// On by default. The value is app-wide (`DockSettings.groupTileMenus`), and the next menu a
/// tile opens follows it. `locked` freezes the switch while the stored preferences are
/// unreadable, leaving the copy readable.
struct TileMenuSettingsCard: View {
    @Binding var isOn: Bool
    var locked: Bool = false

    var body: some View {
        SettingsCard(title: .settingsTileMenusTitle, footnote: .settingsGroupTileMenusHelp) {
            SettingsToggleRow(title: .settingsGroupTileMenus, isOn: $isOn)
                .disabled(locked)
        }
    }
}

#if DEBUG
#Preview("Grouped") {
    TileMenuSettingsCard(isOn: .constant(true))
        .padding(24)
        .frame(width: SettingsMetrics.columnWidth)
}

#Preview("Classic, German, dark, locked") {
    TileMenuSettingsCard(isOn: .constant(false), locked: true)
        .padding(24)
        .frame(width: SettingsMetrics.columnWidth)
        .environment(\.locale, Locale(identifier: "de"))
        .preferredColorScheme(.dark)
}
#endif
