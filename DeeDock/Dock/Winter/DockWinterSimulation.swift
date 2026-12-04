import CoreGraphics
import Foundation
import Observation

/// A left click on the dock, for knocking snow off. `serial` grows with every click, so two clicks
/// on the same spot still count twice.
struct DockWinterTap: Equatable {
    var serial: Int
    /// Panel content coordinates, like ``DockInteraction/pointer``.
    var point: CGPoint
}

/// Steps one dock's ``DockWinterField`` from animation timestamps and keeps the glass geometry
/// it draws on in step with the dock's own spring.
///
/// The dock animates icon sizes with an interpolating spring, so the glass a frame shows is not
/// the target layout. A Canvas cannot follow a SwiftUI animation, so this owner runs the same
/// spring (stiffness 300, damping 30) on its copy of the sizes and derives surfaces and icons
/// from it. Otherwise the snow would land ahead of the glass on every hover.
@MainActor @Observable
final class DockWinterSimulation {
    /// Whether frames have stopped changing the scene. Published only when it flips, a turn after
    /// the frame that flipped it, so the overlay can pause its timeline without mutating
    /// observed state during a view update.
    private(set) var isSettled = false

    @ObservationIgnored private(set) var field = DockWinterField()
    @ObservationIgnored private(set) var surfaces: [CGRect] = []
    @ObservationIgnored private(set) var restingSurfaces: [CGRect] = []
    @ObservationIgnored private var sizes: [CGFloat] = []
    @ObservationIgnored private var velocities: [CGFloat] = []
    @ObservationIgnored private var lastDate: Date?
    @ObservationIgnored private var pendingSettled: Bool?
    /// The last click handed to the field. Starts at the click present when the overlay appears,
    /// so turning winter on does not replay an old click.
    @ObservationIgnored private var handledTap: Int?
    /// The last fresh-snow request handled, from debug settings. Starts at the one present when
    /// the overlay appears, like ``handledTap``.
    @ObservationIgnored private var handledFreshSnow: Int?
    /// The heat frames last stepped with, so the overlay can wake a paused scene when the Mac's
    /// heat moves somewhere the snow would look different. Published a turn after the frame, like
    /// ``isSettled``, so a frame that takes in a new heat lets the overlay pause again.
    private(set) var steppedHeat: CGFloat = 0
    @ObservationIgnored private var pendingHeat: CGFloat?

    /// Starts frost growth over, for when winter begins showing on this dock.
    func restart(animates: Bool) {
        field.restartCreep(animates: animates)
        lastDate = nil
    }

    /// Advances to `date` and returns the field to draw.
    /// - Parameters:
    ///   - layout: The dock's current layout.
    ///   - targetSizes: Icon sizes the dock is animating toward.
    ///   - pointer: The pointer in canvas coordinates, or nil off the dock.
    ///   - tap: The latest click, its point in canvas coordinates. Each serial is used once.
    ///   - heat: The Mac's heat, 0 to 100; snow melts above 70.
    ///   - timeScale: Multiplier on melt and regrowth rates, above 1 only in debug's fast mode.
    ///   - freshSnow: A serial that resets the scene to a full, dry cap when it changes.
    func advance(to date: Date, layout: DockGeometry.Layout, targetSizes: [CGFloat], cornerRadius: CGFloat,
                 pointer: CGPoint?, tap: DockWinterTap?, snowfall: Bool, animates: Bool,
                 heat: CGFloat = 0, timeScale: CGFloat = 1, freshSnow: Int = 0) -> DockWinterField {
        let dt = lastDate.map { CGFloat(date.timeIntervalSince($0)) } ?? 0
        lastDate = date
        springSizes(toward: targetSizes, dt: dt, animates: animates)
        surfaces = layout.islandFrames(sizes: sizes)
        restingSurfaces = layout.islandFrames(sizes: Array(repeating: layout.iconSize, count: sizes.count))
        let centers = layout.centers(sizes: sizes)
        let icons = zip(centers, sizes).map { layout.iconFrame(centerAlong: $0, size: $1) }
        var newTap: CGPoint?
        if let tap, tap.serial != handledTap {
            if handledTap != nil { newTap = tap.point }
            handledTap = tap.serial
        } else if handledTap == nil {
            handledTap = -1
        }
        if freshSnow != handledFreshSnow {
            if handledFreshSnow != nil { field.freshSnow() }
            handledFreshSnow = freshSnow
        }
        if heat != steppedHeat, pendingHeat != heat {
            pendingHeat = heat
            Task { @MainActor [weak self] in
                guard let self, let value = self.pendingHeat else { return }
                self.pendingHeat = nil
                self.steppedHeat = value
            }
        }
        let radius = surfaces.first.map { min(cornerRadius, min($0.width, $0.height) / 2) } ?? cornerRadius
        let knocks = field.knockCount
        field.step(dt, inputs: DockWinterInputs(surfaces: surfaces, cornerRadius: radius, icons: icons, pointer: pointer,
                                                holdsSnow: layout.edge == .bottom, snowfall: snowfall, animates: animates,
                                                canvasSize: layout.canvasSize, tap: newTap, heat: heat,
                                                timeScale: timeScale))
        if field.knockCount > knocks { Analytics.count(.winterKnockOff) }
        let settled = field.isSettled && sizes == targetSizes
        if settled != isSettled, pendingSettled != settled {
            pendingSettled = settled
            Task { @MainActor [weak self] in
                guard let self, let value = self.pendingSettled else { return }
                self.pendingSettled = nil
                self.isSettled = value
            }
        }
        return field
    }

    /// Semi-implicit Euler in small substeps; stable for the dock's spring at any frame rate.
    private func springSizes(toward target: [CGFloat], dt: CGFloat, animates: Bool) {
        guard animates, sizes.count == target.count, dt > 0 else {
            sizes = target
            velocities = Array(repeating: 0, count: target.count)
            return
        }
        var remaining = min(dt, 0.1)
        while remaining > 0 {
            let step = min(remaining, 1.0 / 240)
            for index in sizes.indices {
                let acceleration = -300 * (sizes[index] - target[index]) - 30 * velocities[index]
                velocities[index] += acceleration * step
                sizes[index] += velocities[index] * step
            }
            remaining -= step
        }
        for index in sizes.indices where abs(sizes[index] - target[index]) < 0.05 && abs(velocities[index]) < 0.5 {
            sizes[index] = target[index]
            velocities[index] = 0
        }
    }
}
