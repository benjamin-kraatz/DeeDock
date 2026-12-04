import Foundation
import Observation
import SwiftUI

/// Steps one dock's holiday parts from animation timestamps and routes clicks, drags, and
/// launches to them.
///
/// Like ``DockWinterSimulation``, it runs the dock's own size spring (stiffness 300, damping 30)
/// on a copy of the icon sizes, so the hat rides the glass corner and the cable lifts over icons
/// in step with what the dock draws, not ahead of it.
///
/// Presses arrive as ``DockHolidayGrab`` in panel content coordinates. The panel only reports
/// presses that start on a published hit rect, so every new press belongs to the hat or the lights.
@MainActor @Observable
final class DockHolidaySimulation {
    /// Whether frames have stopped changing the scene apart from steady twinkles and flicker.
    /// Published a turn after it flips, so the overlay can pause without mutating observed state
    /// during a view update.
    private(set) var isSettled = false

    @ObservationIgnored private(set) var hat = DockHolidayHat()
    @ObservationIgnored private(set) var candles = DockHolidayCandles()
    @ObservationIgnored private(set) var lights = DockHolidayLights()
    @ObservationIgnored private(set) var glitter = DockHolidayGlitter()
    @ObservationIgnored private(set) var fuse = DockHolidayFuse()

    @ObservationIgnored private var sizes: [CGFloat] = []
    @ObservationIgnored private var velocities: [CGFloat] = []
    @ObservationIgnored private var lastDate: Date?
    @ObservationIgnored private var pendingSettled: Bool?
    @ObservationIgnored private var previousPointer: CGPoint?
    @ObservationIgnored private var pointerVelocity = CGVector.zero
    @ObservationIgnored private var lastPointerMove: Double = 0
    /// The last press and launch handed on. Nil until the first frame, which adopts whatever is
    /// current so an old press or launch is not replayed when the overlay appears.
    @ObservationIgnored private var handledGrab: Int?
    @ObservationIgnored private var handledLaunch: Int?
    @ObservationIgnored private var lightsHoldGrab = false
    @ObservationIgnored private var lastGrabPoint: CGPoint?

    /// Whether a drag on the lights is in progress, which keeps frames at the display's rate.
    var isDragging: Bool { lightsHoldGrab }
    /// Whether the plug is in. The lights twinkle, and need frames, only while it is.
    var lightsPowered: Bool { lights.powered }

    /// Advances to `date` and returns the frame to draw.
    /// - Parameters:
    ///   - effects: Today's holiday effects.
    ///   - countdown: 0 to 1 through the countdown's ten seconds, nil outside it.
    ///   - tiles: One per entry of `targetSizes`.
    ///   - interaction: Read for the pointer, presses, and launches; written for the hit rects
    ///     and, through the arrangement menu's setter, a pattern switched on the controller.
    func advance(to date: Date, effects: DockHolidayEffects, countdown: Double?, layout: DockGeometry.Layout,
                 targetSizes: [CGFloat], tiles: [DockHolidayIcon], cornerRadius: CGFloat, interaction: DockInteraction,
                 snowCap: Bool, animates: Bool, dark: Bool) -> DockHolidayFrame {
        let time = date.timeIntervalSinceReferenceDate
        let dt = min(0.05, max(0, lastDate.map { CGFloat(date.timeIntervalSince($0)) } ?? 0))
        lastDate = date
        springSizes(toward: targetSizes, dt: dt, animates: animates)
        let surfaces = layout.islandFrames(sizes: sizes)
        let resting = layout.islandFrames(sizes: Array(repeating: layout.iconSize, count: sizes.count))
        let icons = zip(layout.centers(sizes: sizes), sizes).map { layout.iconFrame(centerAlong: $0, size: $1) }
        let offset = interaction.scrollOffset
        let pointer = interaction.pointer.map { CGPoint(x: $0.x - offset, y: $0.y) }
        let trail = trackPointer(pointer, time: time, dt: dt)

        let frame = DockHolidayFrame(dt: animates ? dt : 0, time: time, surfaces: surfaces, restingSurfaces: resting,
                                     cornerRadius: cornerRadius, icons: icons, tiles: tiles, pointer: pointer,
                                     pointerVelocity: pointerVelocity, scale: layout.iconSize / 48, animates: animates,
                                     snowCap: snowCap, canvasSize: layout.canvasSize, dark: dark)
        handleGrab(interaction.holidayGrab, offset: offset, effects: effects, frame: frame, interaction: interaction)
        handleLaunch(interaction.holidayLaunch, frame: frame)

        if effects.hat { hat.step(frame) }
        if effects.candles > 0 { for point in candles.step(frame, lit: effects.candles) { glitter.relight(at: point) } }
        // The lights keep stepping during a drag that outlives their last day, so a held plug is not frozen mid-air.
        if effects.lights || lightsHoldGrab {
            var step = frame
            // Reduce Motion still lets a held plug follow the pointer; nothing else moves.
            if !animates, lightsHoldGrab { step.dt = dt }
            lights.step(step)
        }
        fuse.step(frame, progress: countdown)
        if let head = fuse.head { glitter.fuseEmbers(at: head) }
        glitter.step(frame, active: effects.glitter, trail: trail)

        publishHitRects(effects: effects, offset: offset, interaction: interaction)
        let settled = (!effects.hat || hat.isSettled) && (!effects.lights || lights.isSettled) && candles.isQuiet
            && glitter.isEmpty && !lightsHoldGrab && sizes == targetSizes
        if settled != isSettled, pendingSettled != settled {
            pendingSettled = settled
            Task { @MainActor [weak self] in
                guard let self, let value = self.pendingSettled else { return }
                self.pendingSettled = nil
                self.isSettled = value
            }
        }
        return frame
    }

    /// Smooths the pointer's velocity the way the mockup does, and lets it fade once the pointer stops.
    /// - Returns: This frame's pointer move, for the glitter trail.
    private func trackPointer(_ pointer: CGPoint?, time: Double, dt: CGFloat) -> (CGPoint, CGPoint)? {
        defer { previousPointer = pointer }
        guard let pointer, let previous = previousPointer else {
            pointerVelocity = .zero
            return nil
        }
        if pointer != previous, dt > 0 {
            let step = max(0.008, dt)
            pointerVelocity = CGVector(dx: pointerVelocity.dx * 0.4 + (pointer.x - previous.x) / step * 0.6,
                                       dy: pointerVelocity.dy * 0.4 + (pointer.y - previous.y) / step * 0.6)
            lastPointerMove = time
            return (previous, pointer)
        }
        if time - lastPointerMove > 0.06 {
            let decay = pow(0.02, dt)
            pointerVelocity = CGVector(dx: pointerVelocity.dx * decay, dy: pointerVelocity.dy * decay)
        }
        return nil
    }

    private func handleGrab(_ grab: DockHolidayGrab?, offset: CGFloat, effects: DockHolidayEffects, frame: DockHolidayFrame,
                            interaction: DockInteraction) {
        guard let grab else { handledGrab = handledGrab ?? 0; return }
        let point = CGPoint(x: grab.point.x - offset, y: grab.point.y)
        let start = CGPoint(x: grab.start.x - offset, y: grab.start.y)
        guard let handled = handledGrab else { handledGrab = grab.serial; return }
        if grab.serial != handled {
            handledGrab = grab.serial
            lightsHoldGrab = false
            if effects.hat, hat.hits(start) {
                if hat.hop(animates: frame.animates) { Analytics.count(.holidayHatHop) }
                return
            }
            guard effects.lights, lights.hits(start) else { return }
            lightsHoldGrab = true
            lastGrabPoint = start
            apply(lights.grab(.began(start), frame: frame), interaction: interaction)
            // A quick pull may already be under way, or over, by the first frame that sees the press.
            if point != start { lastGrabPoint = point; apply(lights.grab(.moved(point), frame: frame), interaction: interaction) }
            if grab.released { endLightsGrab(at: point, frame: frame, interaction: interaction) }
            return
        }
        guard lightsHoldGrab else { return }
        if grab.released {
            endLightsGrab(at: point, frame: frame, interaction: interaction)
        } else if point != lastGrabPoint {
            lastGrabPoint = point
            apply(lights.grab(.moved(point), frame: frame), interaction: interaction)
        }
    }

    private func endLightsGrab(at point: CGPoint, frame: DockHolidayFrame, interaction: DockInteraction) {
        lightsHoldGrab = false
        lastGrabPoint = nil
        apply(lights.grab(.ended(point), frame: frame), interaction: interaction)
    }

    private func apply(_ event: DockHolidayLightsEvent?, interaction: DockInteraction) {
        switch event {
        case .togglePattern?:
            // This runs inside the timeline's view update; saving reconfigures every dock, so it
            // waits a turn and reads the settings current then.
            Task { @MainActor [weak interaction] in
                guard let interaction, let set = interaction.arrangementMenu.setWinter else { return }
                var winter = interaction.arrangementMenu.winter
                winter.lightPattern = winter.lightPattern == .cycle ? .twinkle : .cycle
                set(winter)
                Analytics.count(.holidayLightsPattern)
            }
        case .unplugged?: Analytics.count(.holidayLightsPlug(pluggedIn: false))
        case .pluggedIn?: Analytics.count(.holidayLightsPlug(pluggedIn: true))
        case nil: break
        }
    }

    private func handleLaunch(_ launch: DockHolidayLaunch?, frame: DockHolidayFrame) {
        guard let launch else { handledLaunch = handledLaunch ?? 0; return }
        guard let handled = handledLaunch else { handledLaunch = launch.serial; return }
        guard launch.serial != handled else { return }
        handledLaunch = launch.serial
        if let index = frame.tiles.firstIndex(where: { $0.id == launch.slotID }), index < frame.icons.count {
            lights.pulse(atX: frame.icons[index].midX, time: frame.time)
        }
    }

    /// Publishes the parts that take clicks, moved from the scrolled canvas into panel content.
    private func publishHitRects(effects: DockHolidayEffects, offset: CGFloat, interaction: DockInteraction) {
        var rects: [CGRect] = []
        if effects.hat, let rect = hat.hitRect { rects.append(rect) }
        if effects.lights || lightsHoldGrab { rects += lights.hitRects }
        let content = rects.map { $0.offsetBy(dx: offset, dy: 0) }
        if content != interaction.holidayHitRects { interaction.holidayHitRects = content }
    }

    /// Semi-implicit Euler in small substeps, the same spring the dock animates its sizes with.
    private func springSizes(toward target: [CGFloat], dt: CGFloat, animates: Bool) {
        guard animates, sizes.count == target.count, dt > 0 else {
            sizes = target
            velocities = Array(repeating: 0, count: target.count)
            return
        }
        var remaining = dt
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

    /// A copy of today's parts for one Canvas pass, so drawing never reads state the next frame is changing.
    func renderer(effects: DockHolidayEffects, pattern: DockHolidayLightPattern, frame: DockHolidayFrame) -> DockHolidayRenderer {
        DockHolidayRenderer(hat: hat, candles: candles, lights: lights, glitter: glitter, fuse: fuse, effects: effects,
                            pattern: pattern, frame: frame, showsLights: effects.lights || lightsHoldGrab)
    }
}

/// Draws one frame of the holiday parts, back to front: candles, lights, glitter, the hat, then the fuse.
struct DockHolidayRenderer {
    let hat: DockHolidayHat
    let candles: DockHolidayCandles
    let lights: DockHolidayLights
    let glitter: DockHolidayGlitter
    let fuse: DockHolidayFuse
    let effects: DockHolidayEffects
    let pattern: DockHolidayLightPattern
    let frame: DockHolidayFrame
    let showsLights: Bool

    func draw(in context: inout GraphicsContext) {
        if effects.candles > 0 { candles.draw(in: &context, frame: frame) }
        if showsLights { lights.draw(in: &context, frame: frame, pattern: pattern) }
        glitter.draw(in: &context, frame: frame)
        if effects.hat { hat.draw(in: &context) }
        fuse.draw(in: &context, frame: frame)
    }
}
