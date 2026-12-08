import SwiftUI

/// Holo glitter from 30 December to 1 January: four-point glints that flash on the glass rim, and
/// a trail of sparks behind the pointer. Also owns the loose sparks other parts throw: a candle
/// relighting, and the midnight fuse burning along the dock.
///
/// Locked in the mockup as **Holo** colours and **Rim glints** only, so no glitter falls or
/// settles. Glints appear at 30 per second, live 0.5 to 1.3 s, and 35% of them sit just off the
/// rim. Trail sparks fall at 170 pt/s² and vanish where they land on the glass.
struct DockHolidayGlitter {
    private struct Glint {
        var x: CGFloat
        var y: CGFloat
        var life: CGFloat
        let lifetime: CGFloat
        let size: CGFloat
        let rotation: CGFloat
        let color: (r: CGFloat, g: CGFloat, b: CGFloat)
    }

    private struct Spark {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var life: CGFloat = 0
        let lifetime: CGFloat
        let size: CGFloat
        let color: (r: CGFloat, g: CGFloat, b: CGFloat)
        let phase: CGFloat
        let speed: CGFloat
        var gravity: CGFloat = 170
        var drag: CGFloat = 1.5
        /// Glitter sparks flash a star as they turn; fuse sparks are plain embers.
        var flashes = true
    }

    private var glints: [Glint] = []
    private var sparks: [Spark] = []
    private var glintDebt: CGFloat = 0
    private var trailDebt: CGFloat = 0
    private var random = DockWinterRandom(seed: 0x611_77E2)
    private var stillSeeded = false

    /// Whether nothing is left to animate. Glints keep coming while glitter is on.
    var isEmpty: Bool { glints.isEmpty && sparks.isEmpty }

    /// Steps glints and sparks.
    /// - Parameters:
    ///   - active: Whether today has glitter. Loose sparks still finish when it does not.
    ///   - trail: The pointer's move this frame, from and to, for the glitter trail.
    mutating func step(_ frame: DockHolidayFrame, active: Bool, trail: (CGPoint, CGPoint)?) {
        let dt = frame.dt
        guard frame.animates else {
            sparks.removeAll()
            if active, !stillSeeded { seedStill(frame) } else if !active { glints.removeAll() }
            stillSeeded = active
            return
        }
        if stillSeeded { glints.removeAll(); stillSeeded = false }
        if active, !frame.surfaces.isEmpty {
            glintDebt += dt * 30
            while glintDebt > 1 {
                glintDebt -= 1
                glints.append(newGlint(frame))
            }
            if let (from, to) = trail { emitTrail(from: from, to: to, frame: frame) }
        }
        for index in glints.indices.reversed() {
            glints[index].life += dt
            if glints[index].life > glints[index].lifetime { glints.remove(at: index) }
        }
        for index in sparks.indices.reversed() {
            var spark = sparks[index]
            spark.life += dt
            spark.vy += spark.gravity * dt
            spark.vx *= exp(-spark.drag * dt)
            spark.x += spark.vx * dt
            spark.y += spark.vy * dt
            // A falling spark lands on the glass or snow and is gone.
            if spark.vy > 0, let surface = frame.surfaceIndex(atX: spark.x),
               spark.y >= frame.snowTop(atX: spark.x, surface: surface), spark.y < frame.surfaces[surface].minY + 16 {
                sparks.remove(at: index)
                continue
            }
            if spark.life > spark.lifetime || spark.y > frame.canvasSize.height + 6 {
                sparks.remove(at: index)
                continue
            }
            sparks[index] = spark
        }
    }

    /// A burst of warm sparks where a candle relit.
    mutating func relight(at point: CGPoint) {
        for _ in 0..<10 {
            sparks.append(Spark(x: point.x, y: point.y, vx: range(-40, 40), vy: range(-70, -20), lifetime: 0.5, size: 1,
                                color: (1, 0.784, 0.471), phase: random.unit() * 6.28, speed: 8 + random.unit() * 12))
        }
    }

    /// Embers thrown off the burning fuse, three per frame.
    mutating func fuseEmbers(at point: CGPoint) {
        for _ in 0..<3 {
            sparks.append(Spark(x: point.x, y: point.y, vx: range(-70, 70), vy: range(-110, -20), lifetime: range(0.25, 0.55),
                                size: 1, color: (1, 0.784, 0.431), phase: 0, speed: 0, gravity: 200, drag: 2, flashes: false))
        }
    }

    private mutating func range(_ low: CGFloat, _ high: CGFloat) -> CGFloat { low + random.unit() * (high - low) }

    /// A bright holo colour, any hue.
    private mutating func holo() -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        DockHolidayTint.hsl(hue: Double(random.unit()), saturation: 0.9, lightness: 0.78).resolved(random: 0)
    }

    /// One glint somewhere on the glass, weighted by surface width: mostly along the rim, some on
    /// the sides and bottom edge, a few inside the glass near the top.
    private mutating func newGlint(_ frame: DockHolidayFrame) -> Glint {
        let total = frame.surfaces.reduce(0) { $0 + $1.width }
        var pick = random.unit() * total
        var index = 0
        for (k, surface) in frame.surfaces.enumerated() {
            if pick < surface.width { index = k; break }
            pick -= surface.width
            index = k
        }
        let surface = frame.surfaces[index]
        let radius = frame.radius(of: surface)
        var x: CGFloat, y: CGFloat
        let where_ = random.unit()
        if where_ < 0.68 {
            x = surface.minX + random.unit() * surface.width
            y = frame.snowTop(atX: x, surface: index) + range(-3, 2)
        } else if where_ < 0.86 {
            x = random.unit() < 0.5 ? surface.minX + range(-1, 1) : surface.maxX + range(-1, 1)
            y = surface.minY + radius + random.unit() * max(0, surface.height - 2 * radius)
            if random.unit() < 0.4 {
                x = surface.minX + random.unit() * surface.width
                y = surface.maxY + range(-1, 1)
            }
        } else {
            x = surface.minX + random.unit() * surface.width
            y = surface.minY + 3 + random.unit() * 12
        }
        if random.unit() < 0.35 {
            let out = range(2, 7)
            let dx = x - surface.midX, dy = y - surface.midY, length = max(hypot(dx, dy), 1)
            x += dx / length * out
            y += dy / length * out
        }
        return Glint(x: x, y: y, life: 0, lifetime: 0.5 + random.unit() * 0.8, size: 3.5 + pow(random.unit(), 2.5) * 9,
                     rotation: random.unit(), color: holo())
    }

    /// A spark every 7 pt the pointer moves, thrown along with it.
    private mutating func emitTrail(from: CGPoint, to: CGPoint, frame: DockHolidayFrame) {
        trailDebt += hypot(to.x - from.x, to.y - from.y)
        while trailDebt > 7 {
            trailDebt -= 7
            let u = random.unit()
            sparks.append(Spark(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u,
                                vx: frame.pointerVelocity.dx * 0.08 + range(-20, 20), vy: range(-50, 0),
                                lifetime: 0.8 + random.unit() * 0.6, size: 0.9 + random.unit() * 1.2, color: holo(),
                                phase: random.unit() * 6.28, speed: 8 + random.unit() * 12))
        }
        if sparks.count > 400 { sparks.removeFirst(sparks.count - 400) }
    }

    /// Reduce Motion and Low Power Mode get a still scatter of glints at full bloom.
    private mutating func seedStill(_ frame: DockHolidayFrame) {
        guard !frame.surfaces.isEmpty else { return }
        glints = (0..<Int(min(28, frame.surfaces.reduce(0) { $0 + $1.width } / 30))).map { _ in
            var glint = newGlint(frame)
            glint.life = glint.lifetime / 2
            return glint
        }
    }

    // MARK: Drawing

    func draw(in canvas: DockHolidayCanvas, frame: DockHolidayFrame) {
        typealias RGBA = DockWinterGraphics.RGBA
        let t = frame.time
        for spark in sparks {
            let flash = spark.flashes ? pow(abs(cos(CGFloat(t) * spark.speed + spark.phase)), 8) : 1
            let alpha = (1 - spark.life / spark.lifetime) * (spark.flashes ? 0.35 + 0.65 * flash : 1)
            canvas.fill(Path(CGRect(x: spark.x - spark.size / 2, y: spark.y - spark.size / 2, width: spark.size, height: spark.size)),
                        RGBA(spark.color.r, spark.color.g, spark.color.b).opacity(alpha))
            if spark.flashes, flash > 0.8 { Self.star(in: canvas, at: CGPoint(x: spark.x, y: spark.y), size: 3.5, alpha: alpha,
                                                       rotation: spark.phase, color: spark.color) }
        }
        guard !glints.isEmpty else { return }
        // Every glint's star fits a square of its size around it; the smaller star and core sit inside.
        let stars = glints.reduce(CGRect.null) { $0.union(CGRect(x: $1.x - $1.size, y: $1.y - $1.size, width: $1.size * 2, height: $1.size * 2)) }
        canvas.with {
            if !frame.dark { canvas.shadow(RGBA(0.47, 0.35, 0.08).opacity(0.55), radius: 1) }
            let reach = DockHolidayCanvas.shadowReach(radius: 1)
            canvas.layer(in: stars.insetBy(dx: -reach, dy: -reach)) {
                for glint in glints {
                    let envelope = pow(sin(.pi * glint.life / glint.lifetime), 2)
                    Self.star(in: canvas, at: CGPoint(x: glint.x, y: glint.y), size: glint.size * envelope, alpha: envelope,
                              rotation: glint.rotation + glint.life * 0.8, color: glint.color)
                }
            }
        }
        canvas.with {
            canvas.blend(.plusLighter)
            for glint in glints {
                let envelope = pow(sin(.pi * glint.life / glint.lifetime), 2)
                let radius = glint.size * 2.2 * envelope
                guard radius > 1 else { continue }
                let color = RGBA(glint.color.r, glint.color.g, glint.color.b)
                // The gradient fades out at the disc's edge, so filling the disc or its square draws the same.
                canvas.glow(DockHolidayCanvas.stops(color.opacity(0.5), color.opacity(0)), center: CGPoint(x: glint.x, y: glint.y),
                            radius: radius, alpha: envelope)
            }
        }
    }

    /// A four-point star with a smaller one turned 45° behind it and a white core, as the mockup draws.
    static func star(in canvas: DockHolidayCanvas, at point: CGPoint, size: CGFloat, alpha: CGFloat, rotation: CGFloat,
                     color: (r: CGFloat, g: CGFloat, b: CGFloat)) {
        guard size > 0.2, alpha > 0.01 else { return }
        let fill = DockWinterGraphics.RGBA(color.r, color.g, color.b).opacity(alpha)
        let big = CGAffineTransform(translationX: point.x, y: point.y).rotated(by: rotation).scaledBy(x: size, y: size)
        canvas.fill(unitStar.applying(big), fill)
        let small = CGAffineTransform(translationX: point.x, y: point.y).rotated(by: rotation + .pi / 4).scaledBy(x: size * 0.45, y: size * 0.45)
        canvas.fill(unitStar.applying(small), fill)
        let core = max(0.5, size * 0.12)
        canvas.fill(Path(ellipseIn: CGRect(x: point.x - core, y: point.y - core, width: core * 2, height: core * 2)),
                    DockWinterGraphics.RGBA.white.opacity(alpha))
    }

    /// Four concave points of radius 1, built once.
    private static let unitStar: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: -1))
        path.addQuadCurve(to: CGPoint(x: 1, y: 0), control: .zero)
        path.addQuadCurve(to: CGPoint(x: 0, y: 1), control: .zero)
        path.addQuadCurve(to: CGPoint(x: -1, y: 0), control: .zero)
        path.addQuadCurve(to: CGPoint(x: 0, y: -1), control: .zero)
        path.closeSubpath()
        return path
    }()
}
