import Foundation
import Observation

/// Owns one display's ``DockFireworksField`` and steps it from animation timestamps.
///
/// ``isRunning`` drives the view's timeline: true from the first launch until nothing is left
/// alive. The flip back to false is published a turn after the frame that emptied the field, so
/// the view never mutates observed state while SwiftUI evaluates it. ``becameIdle`` then lets
/// the controller order the panel out and release it.
@MainActor @Observable
final class DockFireworksScene {
    private(set) var isRunning = false
    @ObservationIgnored private(set) var field: DockFireworksField
    /// Called once the field is empty and frames have stopped.
    @ObservationIgnored var becameIdle: (() -> Void)?
    @ObservationIgnored private var lastDate: Date?
    @ObservationIgnored private var idleCheckPending = false

    init(size: CGSize, seed: UInt64) {
        field = DockFireworksField(size: size, seed: seed)
    }

    /// Changes the field and starts frames if they had stopped.
    func update(_ change: (inout DockFireworksField) -> Void) {
        change(&field)
        if !isRunning {
            // A fresh run starts at dt 0 rather than catching up the idle gap.
            lastDate = nil
            isRunning = true
        }
    }

    /// Advances to `date` and returns the field to draw. Called from the view's timeline.
    func advance(to date: Date) -> DockFireworksField {
        // Capped so a stalled frame does not throw sparks across the screen.
        let dt = lastDate.map { min(max(CGFloat(date.timeIntervalSince($0)), 0), 0.05) } ?? 0
        lastDate = date
        field.step(dt)
        if isRunning, !field.isAlive, !idleCheckPending {
            idleCheckPending = true
            Task { @MainActor [weak self] in self?.settle() }
        }
        return field
    }

    private func settle() {
        idleCheckPending = false
        guard isRunning, !field.isAlive else { return }
        isRunning = false
        lastDate = nil
        becameIdle?()
    }
}
