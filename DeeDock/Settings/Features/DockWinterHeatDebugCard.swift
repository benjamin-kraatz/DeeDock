#if DEBUG
import SwiftUI

/// Debug builds only: simulates the Mac's heat so the winter snow can be watched melting,
/// dripping, and refreezing without loading the machine. Release builds always read the real
/// thermal state and CPU load.
struct DockWinterHeatDebugCard: View {
    let monitor: DockWinterHeatMonitor

    private var simulating: Binding<Bool> {
        Binding(get: { monitor.override != nil }, set: { monitor.setSimulating($0) })
    }

    private var thermalState: Binding<ProcessInfo.ThermalState> {
        Binding(get: { monitor.override?.thermalState ?? monitor.thermalState },
                set: { monitor.setSimulatedThermalState($0) })
    }

    private var cpuLoad: Binding<Double> {
        Binding(get: { (monitor.override?.cpuLoad ?? monitor.cpuLoad).rounded() },
                set: { monitor.setSimulatedLoad($0) })
    }

    private var fast: Binding<Bool> {
        Binding(get: { monitor.fast }, set: { monitor.fast = $0 })
    }

    var body: some View {
        SettingsCard(title: .winterHeatDebugTitle, footnote: .winterHeatDebugHelp) {
            SettingsRow(title: .winterHeatDebugNow) {
                HStack(spacing: 6) {
                    Text(verbatim: "\(Int(monitor.heat.rounded()))")
                        .monospacedDigit()
                    Text(verbatim: "·").foregroundStyle(.tertiary)
                    Text(Self.title(for: monitor.override?.thermalState ?? monitor.thermalState))
                }
                .foregroundStyle(.secondary)
            }
            SettingsToggleRow(title: .winterHeatDebugSimulate, isOn: simulating)
            SettingsRow(title: .winterHeatDebugThermal) {
                SettingsOptionPicker(title: .winterHeatDebugThermal, options: Self.thermalOptions, selection: thermalState)
                    .fixedSize()
            }
            .disabled(monitor.override == nil)
            SettingsSliderRow(title: .winterHeatDebugLoad, unit: .settingsPercent, value: cpuLoad, range: 0...100, step: 1)
                .disabled(monitor.override == nil)
            SettingsToggleRow(title: .winterHeatDebugFast, isOn: fast)
            SettingsRow(title: .winterHeatDebugScenario) {
                HStack(spacing: 8) {
                    Button(.winterHeatDebugBuild) { monitor.runLongBuild() }
                        .disabled(monitor.isRunningBuild)
                    Button(.winterHeatDebugFreshSnow) { monitor.freshSnow() }
                }
            }
        }
    }

    private static let thermalOptions: [SettingsOption<ProcessInfo.ThermalState>] = [
        SettingsOption(value: .nominal, title: .winterHeatThermalNominal, symbol: "thermometer.snowflake"),
        SettingsOption(value: .fair, title: .winterHeatThermalFair, symbol: "thermometer.low"),
        SettingsOption(value: .serious, title: .winterHeatThermalSerious, symbol: "thermometer.medium"),
        SettingsOption(value: .critical, title: .winterHeatThermalCritical, symbol: "thermometer.high"),
    ]

    private static func title(for state: ProcessInfo.ThermalState) -> LocalizedStringResource {
        thermalOptions.first { $0.value == state }?.title ?? .winterHeatThermalNominal
    }
}

#Preview("Winter heat, debug") {
    DockWinterHeatDebugCard(monitor: .shared)
        .padding(24)
        .frame(width: SettingsMetrics.columnWidth)
}
#endif
