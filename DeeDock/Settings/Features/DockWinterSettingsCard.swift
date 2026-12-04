import SwiftUI

/// DOKK Winter: when the dock shows snow, whether flakes fall, and on which displays, plus the
/// DOKK Holidays extras and their string lights' pattern. App-wide.
struct DockWinterSettingsCard: View {
    @Binding var mode: DockWinterMode
    @Binding var snowfall: Bool
    @Binding var everyDisplay: Bool
    @Binding var holidays: Bool
    @Binding var lightPattern: DockHolidayLightPattern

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
            SettingsToggleRow(title: .winterHolidays, subtitle: .winterHolidaysHelp, isOn: $holidays,
                              disabled: mode == .off)
            SettingsRow(title: .winterLightPattern, subtitle: .winterLightPatternHelp) {
                SettingsOptionPicker(title: .winterLightPattern, options: DockHolidayLightPattern.settingsOptions,
                                     selection: $lightPattern)
                    .fixedSize()
            }
            .disabled(mode == .off || !holidays)
        }
    }
}

extension DockHolidayLightPattern {
    static var settingsOptions: [SettingsOption<Self>] {
        [SettingsOption(value: .cycle, title: .winterLightPatternCycle, symbol: "arrow.triangle.2.circlepath"),
         SettingsOption(value: .twinkle, title: .winterLightPatternTwinkle, symbol: "sparkles")]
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
    DockWinterSettingsCard(mode: .constant(.off), snowfall: .constant(true), everyDisplay: .constant(false),
                           holidays: .constant(true), lightPattern: .constant(.cycle))
        .padding(24)
        .frame(width: SettingsMetrics.columnWidth)
}

#Preview("Winter, seasonal, dark") {
    DockWinterSettingsCard(mode: .constant(.seasonal), snowfall: .constant(true), everyDisplay: .constant(true),
                           holidays: .constant(true), lightPattern: .constant(.twinkle))
        .padding(24)
        .frame(width: SettingsMetrics.columnWidth)
        .preferredColorScheme(.dark)
}
#endif
