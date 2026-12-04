import CoreGraphics
import Foundation
import Observation

/// The Mac's heat for DOKK Winter's melt, shared by every dock: the thermal state, kept current
/// from its notification, and the CPU load, read every few seconds while a dock animates winter.
///
/// Docks call ``trackLoad()`` from a view task; the load is read only while at least one of those
/// tasks runs, and reads stop when the last one is cancelled. Debug builds can replace both
/// readings with simulated ones from Settings.
@MainActor @Observable
final class DockWinterHeatMonitor {
    static let shared = DockWinterHeatMonitor()

    /// The thermal state macOS reports.
    private(set) var thermalState = ProcessInfo.processInfo.thermalState
    /// Busy share of all cores, 0 to 100. Zero while no dock tracks it.
    private(set) var cpuLoad: Double = 0

    #if DEBUG
    /// Simulated readings that replace the real ones.
    struct Override: Equatable {
        var thermalState: ProcessInfo.ThermalState
        var cpuLoad: Double
    }

    /// Simulated readings, or nil to use this Mac's.
    private(set) var override: Override?
    /// Runs every melt and regrowth rate ten times faster, to watch a whole cycle quickly.
    var fast = false
    /// Grows each time Settings asks for fresh snow; docks reset their scene when it changes.
    private(set) var freshSnowSerial = 0
    /// Whether the scripted long build is driving ``override``.
    private(set) var isRunningBuild = false
    @ObservationIgnored private var buildTask: Task<Void, Never>?
    #endif

    @ObservationIgnored private var demand = 0
    @ObservationIgnored private var sampler: Task<Void, Never>?
    @ObservationIgnored private var reader = DockWinterCPULoad()
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    private init() {
        observer = NotificationCenter.default.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification,
                                                          object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.thermalState = ProcessInfo.processInfo.thermalState }
        }
    }

    /// The heat, 0 to 100, from the thermal state and CPU load; see ``DockWinterHeat``.
    var heat: CGFloat {
        #if DEBUG
        if let override { return DockWinterHeat.heat(thermal: override.thermalState, cpuLoad: override.cpuLoad) }
        #endif
        return DockWinterHeat.heat(thermal: thermalState, cpuLoad: cpuLoad)
    }

    /// Multiplier on melt and regrowth rates: 1, or 10 while debug's fast mode is on.
    var timeScale: CGFloat {
        #if DEBUG
        if fast { return 10 }
        #endif
        return 1
    }

    /// Keeps ``cpuLoad`` current until the calling task is cancelled. Each dock's winter scene
    /// calls this from `.task` while it animates, so the load is not read while no dock can melt.
    func trackLoad() async {
        demand += 1
        if demand == 1 { startSampling() }
        // Parks until cancelled; the sleep throws at once on cancellation.
        while !Task.isCancelled { try? await Task.sleep(for: .seconds(60)) }
        demand -= 1
        if demand == 0 { stopSampling() }
    }

    private func startSampling() {
        sampler?.cancel()
        sampler = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if let load = self.reader.sample() { self.cpuLoad = load }
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private func stopSampling() {
        sampler?.cancel()
        sampler = nil
        reader = DockWinterCPULoad()
        cpuLoad = 0
    }

    #if DEBUG
    /// Turns simulated readings on, starting from the real ones, or off.
    func setSimulating(_ on: Bool) {
        stopBuild()
        override = on ? Override(thermalState: thermalState, cpuLoad: cpuLoad) : nil
    }

    func setSimulatedThermalState(_ state: ProcessInfo.ThermalState) {
        stopBuild()
        override = Override(thermalState: state, cpuLoad: override?.cpuLoad ?? cpuLoad)
    }

    func setSimulatedLoad(_ load: Double) {
        stopBuild()
        override = Override(thermalState: override?.thermalState ?? thermalState, cpuLoad: load)
    }

    /// Clears every dock's snow scene back to a full cap and grown frost.
    func freshSnow() {
        freshSnowSerial += 1
    }

    /// Plays a long build: the load jumps at once, and the thermal state follows it up and back
    /// down with a lag, the way a real Mac heats and cools. 32 seconds in fast mode, ten times
    /// that at real pace.
    func runLongBuild() {
        stopBuild()
        let from = override?.cpuLoad ?? cpuLoad
        let stretch = fast ? 1.0 : 10.0
        isRunningBuild = true
        buildTask = Task { [weak self] in
            let start = ContinuousClock.now
            while !Task.isCancelled {
                let elapsed = ContinuousClock.now - start
                let t = (Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18) / stretch
                guard let self else { return }
                guard t < 32 else { break }
                self.override = Self.build(at: t, from: from)
                try? await Task.sleep(for: .milliseconds(100))
            }
            self?.isRunningBuild = false
        }
    }

    private func stopBuild() {
        buildTask?.cancel()
        buildTask = nil
        isRunningBuild = false
    }

    /// The scripted build's readings `t` seconds in, on the fast timeline.
    private static func build(at t: Double, from load: Double) -> Override {
        let cpu = t < 3 ? load + (96 - load) * t / 3 : t < 18 ? 94 + 3 * sin(t * 2) : 12
        let thermal: ProcessInfo.ThermalState = switch t {
        case ..<3: .nominal
        case ..<6: .fair
        case ..<11: .serious
        case ..<20: .critical
        case ..<25: .serious
        case ..<30: .fair
        default: .nominal
        }
        return Override(thermalState: thermal, cpuLoad: cpu)
    }
    #endif
}
