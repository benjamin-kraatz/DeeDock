import SwiftUI

/// "✦ What powers it" and "Helpers": which on-device engines are available and what each helper
/// may do for Flix Pick's ranking. Every helper degrades on its own: without an engine it does
/// nothing and Flix Pick still ranks by recency and kind.
struct FlixIntelligenceCard: View {
    @Binding var settings: FlixSettings
    let engines: FlixEngineStatus
    let forgetPicks: () -> Void

    var body: some View {
        SettingsCard(title: .flixSettingsWhatPowersIt) {
            FlixEngineRow(title: .flixEngineLookout, subtitle: .flixEngineLookoutHelp, state: engines.lookout,
                          readyLabel: { detail in detail.map { .flixEngineOnFolders($0) } ?? .flixEngineOn })
            FlixEngineRow(title: .flixReaderAppleIntelligence, subtitle: .flixEngineAppleIntelligenceHelp,
                          state: engines.appleIntelligence, readyLabel: { _ in .flixEngineAvailable })
        }
        SettingsCard(title: .flixSettingsHelpers) {
            SettingsToggleRow(title: .flixSettingsReadFiles, subtitle: .flixSettingsReadFilesHelp,
                              isOn: $settings.writesCaptions)
            SettingsToggleRow(title: .flixSettingsThreads, subtitle: .flixSettingsThreadsHelp, isOn: $settings.groupsThreads)
            SettingsToggleRow(title: .flixSettingsSensitiveGuard, subtitle: .flixSettingsSensitiveGuardHelp,
                              isOn: $settings.guardsSensitiveFiles)
            SettingsToggleRow(title: .flixSettingsHideNoise, subtitle: .flixSettingsHideNoiseHelp, isOn: $settings.hidesNoise)
            SettingsRow(title: .flixSettingsPickMemory, subtitle: .flixSettingsPickMemoryHelp) {
                HStack(spacing: 8) {
                    Button(action: forgetPicks) { Text(.flixSettingsForget) }
                        .controlSize(.small)
                    Toggle(isOn: $settings.learnsDragDestinations) { Text(.flixSettingsPickMemory) }
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }
        }
    }
}

/// One engine: what it does and whether this Mac has it.
private struct FlixEngineRow: View {
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource
    let state: FlixEngineStatus.State
    /// Green: everything here runs on this Mac.
    var readyTint: Color = .green
    let readyLabel: (Int?) -> LocalizedStringResource

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .foregroundStyle(tint)
                .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .fixedSize()
                .accessibilityLabel(Text(label))
        }
    }

    private var label: LocalizedStringResource {
        switch state {
        case .ready(let detail): readyLabel(detail)
        case .off: .flixEngineOff
        case .needsSetup: .flixEngineNeedsSetup
        case .unavailable: .flixEngineUnavailable
        }
    }

    private var tint: Color {
        switch state {
        case .ready: readyTint
        case .off, .unavailable: .secondary
        case .needsSetup: .accentColor
        }
    }
}
