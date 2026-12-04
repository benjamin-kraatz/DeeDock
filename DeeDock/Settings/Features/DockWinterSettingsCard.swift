import SwiftUI

/// DOKK Winter: when the dock shows snow, whether flakes fall, and on which displays. App-wide.
struct DockWinterSettingsCard: View {
    @Binding var mode: DockWinterMode
    @Binding var snowfall: Bool
    @Binding var everyDisplay: Bool

    var body: some View {
        SettingsCard(title: .winterTitle, footnote: .winterSettingsHelp) {
            SettingsRow(title: .winterShowSnow) {
                SettingsOptionPicker(title: .winterShowSnow, options: DockWinterMode.settingsOptions, selection: $mode)
                    .fixedSize()
            }
            SettingsToggleRow(title: .winterSnowfall, subtitle: .winterSnowfallHelp, isOn: $snowfall,
                              disabled: mode == .off)
            SettingsToggleRow(title: .winterEveryDisplay, subtitle: .winterEveryDisplayHelp, isOn: $everyDisplay,
                              disabled: mode == .off)
        }
    }
}

extension DockWinterMode {
    static var settingsOptions: [SettingsOption<Self>] {
        [SettingsOption(value: .off, title: .winterModeOff, symbol: "circle.slash"),
         SettingsOption(value: .seasonal, title: .winterModeSeasonal, symbol: "calendar"),
         SettingsOption(value: .always, title: .winterModeAlways, symbol: "snowflake")]
    }
}

#if DEBUG
#Preview("Winter, off") {
    DockWinterSettingsCard(mode: .constant(.off), snowfall: .constant(true), everyDisplay: .constant(false))
        .padding(24)
        .frame(width: SettingsMetrics.columnWidth)
}

#Preview("Winter, seasonal, dark") {
    DockWinterSettingsCard(mode: .constant(.seasonal), snowfall: .constant(true), everyDisplay: .constant(true))
        .padding(24)
        .frame(width: SettingsMetrics.columnWidth)
        .preferredColorScheme(.dark)
}
#endif
