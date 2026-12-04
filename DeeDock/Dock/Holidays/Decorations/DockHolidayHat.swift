import SwiftUI

/// The Nikolaus hat on 6 December, sitting on the leading corner of the dock's first glass surface.
///
/// The pompom hangs on a damped pendulum driven by the hat's own acceleration, so it swings when
/// magnification moves the corner. A quick pointer pass flicks it, and a click makes the hat hop
/// with a squash on landing. All tuned values come from `docs/mockups/dokk-holidays.html`.
///
/// Hat geometry is authored in "hat units" around the brim's centre, for a 48 pt icon, with y up
/// the hat as negative values. ``Pose`` places that space on the canvas.
struct DockHolidayHat {
    /// Where the hat sits on the canvas this frame.
    struct Pose: Equatable {
        var x: CGFloat
        var y: CGFloat
        /// Radians, clockwise on screen.
        var rotation: CGFloat
        var scale: CGFloat
    }

    /// The pompom's rest angle and pendulum length, in hat units.
    private static let restAngle: CGFloat = 1.95
    private static let length: CGFloat = 20
    /// The pendulum's pivot: where the cone bends over, in hat units.
    private static let pivot = CGPoint(x: 3, y: -42)

    private(set) var pose: Pose?
    /// Pompom angle from the cone's axis, and its angular velocity.
    private var angle = restAngle
    private var angularVelocity: CGFloat = 0
    /// Squash spring: positive squashes the hat wide and low.
    private var squash: CGFloat = 0
    private var squashVelocity: CGFloat = 0
    /// Seconds into the current hop, or nil while the hat sits.
    private var jump: CGFloat?
    private var previous: CGPoint?
    private var previousVelocity = CGVector.zero

    /// Whether the hat has stopped moving, so the overlay can let its frames rest.
    var isSettled: Bool {
        jump == nil && abs(angle - Self.restAngle) < 0.003 && abs(angularVelocity) < 0.01
            && abs(squash) < 0.002 && abs(squashVelocity) < 0.01
    }

    /// The click region, a circle around the cone, as a square in canvas coordinates.
    var hitRect: CGRect? {
        guard let pose else { return nil }
        let center = hitCenter(pose)
        let radius = 26 * pose.scale
        return CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    /// Whether a canvas point lands on the hat.
    func hits(_ point: CGPoint) -> Bool {
        guard let pose else { return false }
        let center = hitCenter(pose)
        return hypot(point.x - center.x, point.y - center.y) < 26 * pose.scale
    }

    /// A click on the hat: it hops 18 pt and its pompom kicks. Ignored mid-hop and with motion off.
    /// - Returns: Whether the hat hopped.
    mutating func hop(animates: Bool) -> Bool {
        guard animates, jump == nil else { return false }
        jump = 0
        angularVelocity += 10
        return true
    }

    mutating func step(_ frame: DockHolidayFrame) {
        guard var pose = cornerPose(frame) else { self.pose = nil; return }
        let dt = frame.dt
        if let elapsed = jump {
            let next = elapsed + dt
            let progress = next / 0.42
            if progress >= 1 {
                jump = nil
                squashVelocity += 7
            } else {
                jump = next
                pose.y -= 18 * 4 * progress * (1 - progress)
            }
        }
        guard frame.animates else {
            angle = Self.restAngle; angularVelocity = 0; squash = 0; squashVelocity = 0; jump = nil
            previous = nil; previousVelocity = .zero
            self.pose = pose
            return
        }
        squashVelocity += (-170 * squash - 13 * squashVelocity) * dt
        squash += squashVelocity * dt
        if let previous, dt > 0 {
            // The pendulum feels the anchor's acceleration, rotated into the hat's own frame.
            let velocity = CGVector(dx: (pose.x - previous.x) / dt, dy: (pose.y - previous.y) / dt)
            var ax = (velocity.dx - previousVelocity.dx) / dt, ay = (velocity.dy - previousVelocity.dy) / dt
            let magnitude = hypot(ax, ay)
            if magnitude > 8000 { ax *= 8000 / magnitude; ay *= 8000 / magnitude }
            previousVelocity = velocity
            let c = cos(-pose.rotation), s = sin(-pose.rotation)
            let lx = (ax * c - ay * s) / pose.scale, ly = (ax * s + ay * c) / pose.scale
            var acceleration = -55 * (angle - Self.restAngle) - 4.2 * angularVelocity
                - (lx * cos(angle) + ly * sin(angle)) / Self.length * 0.5
            // A quick pointer pass near the pompom flicks it along the pointer's motion.
            if let pointer = frame.pointer, hypot(frame.pointerVelocity.dx, frame.pointerVelocity.dy) > 30 {
                let tip = tipPoint(pose)
                if hypot(pointer.x - tip.x, pointer.y - tip.y) < 16 * pose.scale {
                    let tx = cos(angle), ty = sin(angle)
                    let wx = tx * cos(pose.rotation) - ty * sin(pose.rotation)
                    let wy = tx * sin(pose.rotation) + ty * cos(pose.rotation)
                    acceleration += (frame.pointerVelocity.dx * wx + frame.pointerVelocity.dy * wy) / Self.length * 1.6
                }
            }
            angularVelocity = min(30, max(-30, angularVelocity + acceleration * dt))
            angle = min(Self.restAngle + 1.1, max(Self.restAngle - 1.5, angle + angularVelocity * dt))
        }
        previous = CGPoint(x: pose.x, y: pose.y)
        self.pose = pose
    }

    /// The leading corner of the first surface, 240° around its corner arc, sitting into the snow.
    private func cornerPose(_ frame: DockHolidayFrame) -> Pose? {
        guard let surface = frame.surfaces.first else { return nil }
        let radius = frame.radius(of: surface)
        let theta = 240 * CGFloat.pi / 180
        let x = surface.minX + radius + (radius - 3) * cos(theta)
        let glassY = surface.minY + radius + (radius - 3) * sin(theta)
        let cap = frame.glassTop(atX: x, surface: 0) - frame.snowTop(atX: x, surface: 0)
        return Pose(x: x, y: glassY - cap * 0.7, rotation: -.pi / 6, scale: frame.scale)
    }

    private func hitCenter(_ pose: Pose) -> CGPoint {
        CGPoint(x: pose.x + 20 * pose.scale * sin(pose.rotation), y: pose.y - 20 * pose.scale * cos(pose.rotation))
    }

    private func tipPoint(_ pose: Pose) -> CGPoint {
        let lx = (Self.pivot.x + Self.length * sin(angle)) * pose.scale
        let ly = (Self.pivot.y - Self.length * cos(angle)) * pose.scale
        return CGPoint(x: pose.x + lx * cos(pose.rotation) - ly * sin(pose.rotation),
                       y: pose.y + lx * sin(pose.rotation) + ly * cos(pose.rotation))
    }

    // MARK: Drawing

    func draw(in context: inout GraphicsContext) {
        guard let pose else { return }
        var g = context
        g.translateBy(x: pose.x, y: pose.y)
        g.rotate(by: .radians(pose.rotation))
        g.scaleBy(x: pose.scale * (1 + 0.14 * squash), y: pose.scale * (1 - 0.16 * squash))
        let tip = CGPoint(x: Self.pivot.x + Self.length * sin(angle), y: Self.pivot.y - Self.length * cos(angle))
        let cone = Self.cone(tip: tip)
        let shadowScale = pose.scale

        var body = g
        body.addFilter(.shadow(color: .black.opacity(0.35), radius: 2.5 * shadowScale, x: 0, y: 2 * shadowScale))
        body.fill(cone, with: .linearGradient(Gradient(stops: [
            .init(color: Color(red: 0.941, green: 0.282, blue: 0.290), location: 0),
            .init(color: Color(red: 0.784, green: 0.125, blue: 0.165), location: 0.55),
            .init(color: Color(red: 0.557, green: 0.067, blue: 0.094), location: 1),
        ]), startPoint: CGPoint(x: -18, y: -46), endPoint: CGPoint(x: 18, y: -6)))

        var shine = g
        shine.clip(to: cone)
        shine.fill(Path(CGRect(x: -40, y: -80, width: 90, height: 80)),
                   with: .radialGradient(Gradient(colors: [.white.opacity(0.24), .white.opacity(0)]),
                                         center: CGPoint(x: -8, y: -38), startRadius: 1, endRadius: 28))
        var fold = Path()
        fold.move(to: CGPoint(x: 8, y: -34))
        fold.addQuadCurve(to: CGPoint(x: 10, y: -19), control: CGPoint(x: 12, y: -26))
        shine.stroke(fold, with: .color(Color(red: 0.275, green: 0, blue: 0.031).opacity(0.4)),
                     style: StrokeStyle(lineWidth: 2.4, lineCap: .round))

        var fur = g
        fur.addFilter(.shadow(color: Color(red: 0, green: 0.04, blue: 0.12).opacity(0.35), radius: 2 * shadowScale,
                              x: 0, y: 1.5 * shadowScale))
        let furGradient = Gradient(colors: [.white, Color(red: 0.843, green: 0.878, blue: 0.933)])
        fur.fill(Self.brim, with: .linearGradient(furGradient, startPoint: CGPoint(x: 0, y: -17), endPoint: CGPoint(x: 0, y: 1)))

        var pompom = g
        pompom.translateBy(x: tip.x, y: tip.y)
        pompom.rotate(by: .radians(angle))
        pompom.addFilter(.shadow(color: Color(red: 0, green: 0.04, blue: 0.12).opacity(0.3), radius: 1.5 * shadowScale,
                                 x: 0, y: shadowScale))
        pompom.fill(Self.pompom, with: .radialGradient(Gradient(colors: [.white, Color(red: 0.827, green: 0.863, blue: 0.922)]),
                                                       center: CGPoint(x: -2, y: -2), startRadius: 1, endRadius: 8))
    }

    /// The cone, bent over towards the pompom at `tip`: brim corners, then a bulge to the bend,
    /// to the tip, and back down the far side.
    private static func cone(tip: CGPoint) -> Path {
        let bend = CGPoint(x: -1, y: -52), under = CGPoint(x: 9, y: -34)
        let d1 = CGVector(dx: tip.x - bend.x, dy: tip.y - bend.y), l1 = max(hypot(d1.dx, d1.dy), 1)
        let d2 = CGVector(dx: under.x - tip.x, dy: under.y - tip.y), l2 = max(hypot(d2.dx, d2.dy), 1)
        var path = Path()
        path.move(to: CGPoint(x: -17, y: -9))
        path.addQuadCurve(to: bend, control: CGPoint(x: -19, y: -38))
        path.addQuadCurve(to: tip, control: CGPoint(x: (bend.x + tip.x) / 2 + d1.dy / l1 * 6, y: (bend.y + tip.y) / 2 - d1.dx / l1 * 6))
        path.addQuadCurve(to: under, control: CGPoint(x: (tip.x + under.x) / 2 + d2.dy / l2 * 3, y: (tip.y + under.y) / 2 - d2.dx / l2 * 3))
        path.addQuadCurve(to: CGPoint(x: 17, y: -9), control: CGPoint(x: 16, y: -24))
        path.closeSubpath()
        return path
    }

    /// Fluffy fur on the brim and pompom: a rounded band or ball with seeded bumps, unioned once
    /// into one outline so the fill and its shadow have no seams where bumps overlap.
    private static let (brim, pompom): (Path, Path) = {
        var random = DockWinterRandom(seed: 42)
        var brim = Path(roundedRect: CGRect(x: -22, y: -14, width: 44, height: 13), cornerRadius: 6.5)
        for row in [(-13.5, 2.7, 1.3), (-1.5, 2.3, 1.1)] {
            for k in 0...12 {
                let x = -21 + CGFloat(k) * 42 / 12 + (random.unit() - 0.5) * 2
                let r = CGFloat(row.1) + random.unit() * CGFloat(row.2)
                brim = brim.union(Path(ellipseIn: CGRect(x: x - r, y: CGFloat(row.0) - r, width: r * 2, height: r * 2)))
            }
        }
        var pompom = Path(ellipseIn: CGRect(x: -5.4, y: -5.4, width: 10.8, height: 10.8))
        for k in 0..<11 {
            let a = CGFloat(k) / 11 * 6.283 + random.unit() * 0.3
            let r = 2 + random.unit() * 0.9, d = 4.4 + random.unit() * 0.8
            pompom = pompom.union(Path(ellipseIn: CGRect(x: cos(a) * d - r, y: sin(a) * d - r, width: r * 2, height: r * 2)))
        }
        return (brim, pompom)
    }()
}
