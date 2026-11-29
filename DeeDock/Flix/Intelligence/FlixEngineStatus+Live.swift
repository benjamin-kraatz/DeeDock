import Foundation
import FoundationModels

extension FlixEngineStatus {
    /// What this Mac offers right now, for Settings' "What powers it" rows: Lookout from its settings,
    /// Apple Intelligence from the system model's availability. Reads no files and starts nothing.
    ///
    /// - Parameter lookout: Lookout's current settings; nil reads the saved ones.
    @MainActor
    static func current(lookout: LookoutSettings? = nil) -> FlixEngineStatus {
        let lookout = lookout ?? LookoutSettingsRepository(defaults: .standard).loadOrDefault()
        let lookoutState: State = lookout.isActive ? .ready(detail: lookout.selection.folders.count)
            : lookout.setupCompleted ? .off : .needsSetup
        let appleState = state(of: SystemLanguageModel.default.availability)
        return FlixEngineStatus(lookout: lookoutState, appleIntelligence: appleState)
    }

    /// The system model's availability as an engine state.
    static func state(of availability: SystemLanguageModel.Availability) -> State {
        switch availability {
        case .available: .ready(detail: nil)
        case .unavailable(.appleIntelligenceNotEnabled): .off
        case .unavailable(.modelNotReady): .needsSetup
        case .unavailable: .unavailable
        }
    }
}
