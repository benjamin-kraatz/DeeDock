import SwiftUI

/// Drawing for ``DockHolidayLights``, ported from the approved mockup. Two passes: the body (cable,
/// outlet, pigtail, controller, plug, bulbs, sparks) and a glow pass in `.screen`, like the
/// mockup's glow canvas layered over its body canvas.
nonisolated extension DockHolidayLights {
    private typealias RGBA = DockWinterGraphics.RGBA

    /// The four patterns a frame can show. ``DockHolidayLightPattern/cycle`` runs through them in turn.
    enum Mode: Int {
        case steady, twinkle, chase, glow
    }

    /// Bright saturated colours for the DOKK tile, whose tint is a rainbow: one per bulb index.
    private static let multi: [(CGFloat, CGFloat, CGFloat)] = [
        (255, 66, 66), (255, 205, 60), (60, 220, 110), (70, 150, 255), (255, 95, 215), (255, 140, 50),
    ].map { ($0.0 / 255, $0.1 / 255, $0.2 / 255) }

    private static let cableColor = RGBA(0.078, 0.157, 0.102)          // #14281a
    private static let cableSheen = RGBA(0.47, 0.667, 0.51).opacity(0.35)
    private static let bulbSocketColor = RGBA(0.114, 0.2, 0.141)        // #1d3324
    private static let sparkColor: (CGFloat, CGFloat, CGFloat) = (1, 0.839, 0.588)

    // Shapes in their own coordinates, built once.
    private static let bulbShape = Path(ellipseIn: CGRect(x: -2.7, y: -11.7, width: 5.4, height: 8.6))
    private static let bulbSocket = Path(CGRect(x: -1.9, y: -3.4, width: 3.8, height: 3.6))
    private static let controllerBody = Path(roundedRect: CGRect(x: -7, y: -4.5, width: 14, height: 9), cornerRadius: 2.5)
    private static let controllerLED = Path(ellipseIn: CGRect(x: -4.3, y: -1.3, width: 2.6, height: 2.6))
    private static let controllerButton = Path(roundedRect: CGRect(x: 1, y: -2, width: 4, height: 4), cornerRadius: 1)
    private static let plugPins: Path = {
        var path = Path()
        path.addRect(CGRect(x: 7, y: -3.4, width: 6, height: 1.3))
        path.addRect(CGRect(x: 7, y: 2.1, width: 6, height: 1.3))
        return path
    }()
    private static let plugBody: Path = {
        var path = Path()
        path.addLines([CGPoint(x: -2, y: -3), CGPoint(x: 2, y: -5.5), CGPoint(x: 7, y: -6),
                       CGPoint(x: 7, y: 6), CGPoint(x: 2, y: 5.5), CGPoint(x: -2, y: 3)])
        path.closeSubpath()
        return path
    }()
    /// A four-pointed sparkle of radius 1 with a smaller one turned 45° inside it.
    private static let star: Path = {
        func point(_ r: CGFloat) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: -r))
            path.addQuadCurve(to: CGPoint(x: r, y: 0), control: .zero)
            path.addQuadCurve(to: CGPoint(x: 0, y: r), control: .zero)
            path.addQuadCurve(to: CGPoint(x: -r, y: 0), control: .zero)
            path.addQuadCurve(to: CGPoint(x: 0, y: -r), control: .zero)
            path.closeSubpath()
            return path
        }
        var path = point(1)
        path.addPath(point(0.45), transform: CGAffineTransform(rotationAngle: .pi / 4))
        return path
    }()

    /// One bulb as placed this frame.
    private struct Bulb {
        var x: CGFloat, y: CGFloat, angle: CGFloat
        var color: (CGFloat, CGFloat, CGFloat)
        var brightness: CGFloat
    }

    /// Draws the cable, bulbs with their glow, the controller, the pigtail, the plug, and the outlet.
    func draw(in canvas: DockHolidayCanvas, frame: DockHolidayFrame, pattern: DockHolidayLightPattern) {
        guard rope.count >= 2, pig.count == Style.pigLinks else { return }
        let mode = Self.mode(at: frame.time, pattern: pattern, animates: frame.animates)

        // Cable: a dark green wire with a faint lighter strand along its top, read as two twisted strands.
        let cable = Self.smoothPath(rope)
        canvas.stroke(cable, Self.cableColor, lineWidth: 2, cap: .round, join: .round)
        canvas.with {
            canvas.translate(0, -0.5)
            canvas.stroke(cable, Self.cableSheen, lineWidth: 0.6, cap: .round, join: .round)
        }

        drawOutlet(in: canvas)
        canvas.stroke(Self.smoothPath(pig), Self.cableColor, lineWidth: 1.8, cap: .round, join: .round)
        let led = ledColor(mode)
        let controllerAngle = self.controllerAngle
        drawController(in: canvas, led: led, angle: controllerAngle)
        drawPlug(in: canvas)

        let bulbs = placeBulbs(frame: frame, mode: mode)
        for bulb in bulbs { drawBulbBody(bulb, in: canvas) }
        drawSparks(in: canvas, time: frame.time)

        canvas.with {
            canvas.blend(.screen)
            let last = Style.pigLinks - 1
            if let drag, drag.index == last, !powered {
                let d = Self.distance(pig[last].point, outlet)
                if d < 34 {
                    canvas.stroke(Path(ellipseIn: CGRect(x: outlet.x - 13, y: outlet.y - 13, width: 26, height: 26)),
                                  RGBA(1, 0.863, 0.588).opacity(0.8 * (1 - d / 34)), lineWidth: 1.6)
                }
            }
            if powered {
                let c = controllerCenter
                let center = CGPoint(x: c.x - cos(controllerAngle) * 3, y: c.y - sin(controllerAngle) * 3)
                canvas.fill(Path(ellipseIn: CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)),
                            Self.color(led).opacity(0.5))
            }
            for bulb in bulbs { drawBulbGlow(bulb, in: canvas) }
        }
    }

    // MARK: Pattern

    /// The pattern showing at `time`. Without animation the bulbs burn steady.
    static func mode(at time: Double, pattern: DockHolidayLightPattern, animates: Bool) -> Mode {
        guard animates else { return .steady }
        switch pattern {
        case .twinkle: return .twinkle
        case .cycle:
            let slot = Int(floor(time / Style.patternLength)) % 4
            return Mode(rawValue: (slot + 4) % 4) ?? .steady
        }
    }

    /// Bulb `k`'s brightness from the pattern, launch pulses, the pointer, and the power state.
    /// Up to 1.5 before the power level; above 1 only the glow grows.
    private func brightness(_ k: Int, x: CGFloat, y: CGFloat, distance: CGFloat, mode: Mode, frame: DockHolidayFrame) -> CGFloat {
        let t = frame.time, kd = Double(k)
        var b: Double
        switch mode {
        case .steady:
            b = 1
        case .twinkle:
            b = 0.3 + 0.7 * pow(0.5 + 0.5 * sin(t * (0.7 + dockHolidayHash(kd * 7) * 1.6) + dockHolidayHash(kd) * 6.28), 3)
            if dockHolidayHash(kd * 13 + floor(t * 3)) < 0.025 { b = 1.2 }
        case .chase:
            b = 0.14 + 0.9 * pow(0.5 + 0.5 * cos(6.2832 * (kd / 3 - t * 1.6)), 6)
        case .glow:
            b = 0.22 + 0.78 * (0.5 + 0.5 * sin(t * 1.4 + Double(k % 2) * .pi))
        }
        var level = CGFloat(b)
        for pulse in pulses {
            let age = CGFloat(t - pulse.start)
            guard age >= 0 else { continue }
            let d = abs(abs(x - pulse.x) - age * Style.pulseSpeed)
            level += exp(-d * d / 300) * (1 - age / CGFloat(Style.pulseLife)) * 1.1
        }
        if let pointer = frame.pointer {
            let d = Self.distance(pointer, CGPoint(x: x, y: y))
            if d < Style.hoverRadius { level += Style.hoverGain * (1 - d / Style.hoverRadius) }
        }
        return min(1.5, level) * powerLevel(distance: distance, time: t, animates: frame.animates)
    }

    // MARK: Bulbs

    /// Bulbs every ``DockHolidayLightsStyle/bulbSpacing`` along the cable, each standing out from
    /// the nearest glass surface and tilted a little left and right in turn. Takes the tint of the
    /// nearest icon; the DOKK tile's rainbow gives a hue per bulb index.
    private func placeBulbs(frame: DockHolidayFrame, mode: Mode) -> [Bulb] {
        let n = rope.count
        let total = cableLength > 0 ? cableLength : Self.ropeLength(rope)
        var bulbs: [Bulb] = []
        bulbs.reserveCapacity(Int(total / Style.bulbSpacing) + 1)
        var j = 1
        var before: CGFloat = 0
        var segment = Self.distance(rope[1].point, rope[0].point)
        var along = Style.firstBulb
        var k = 0
        while along < total - Style.bulbEndInset {
            // Walk to the link containing `along`, like the mockup's cumulative-length search.
            while j < n - 1 && before + segment < along {
                before += segment
                j += 1
                segment = Self.distance(rope[j].point, rope[j - 1].point)
            }
            let a = rope[j - 1], b = rope[j]
            let u = segment > 0 ? (along - before) / segment : 0
            let x = a.x + (b.x - a.x) * u, y = a.y + (b.y - a.y) * u
            let tl = max(segment, 1)
            var nx = -(b.y - a.y) / tl, ny = (b.x - a.x) / tl
            if let surface = Self.nearestSurface(frame.surfaces, x: x) {
                let cx = surface.midX, cy = surface.minY + surface.height * 0.7
                if (x - cx) * nx + (y - cy) * ny < 0 { nx = -nx; ny = -ny }
            }
            let angle = atan2(ny, nx) + .pi / 2 + (k % 2 == 1 ? Style.bulbTilt : -Style.bulbTilt)
            let distance = total - along + CGFloat(Style.pigLinks - 1) * Style.pigLinkLength
            bulbs.append(Bulb(x: x + nx * 0.6, y: y + ny * 0.6, angle: angle, color: bulbColor(k, x: x, frame: frame),
                              brightness: brightness(k, x: x, y: y, distance: distance, mode: mode, frame: frame)))
            along += Style.bulbSpacing
            k += 1
        }
        return bulbs
    }

    private func bulbColor(_ k: Int, x: CGFloat, frame: DockHolidayFrame) -> (CGFloat, CGFloat, CGFloat) {
        switch frame.tint(nearX: x) {
        case .rgb(let r, let g, let b): (r, g, b)
        case .rainbow: Self.multi[k % Self.multi.count]
        }
    }

    private func drawBulbBody(_ bulb: Bulb, in canvas: DockHolidayCanvas) {
        let on = min(1, bulb.brightness)
        let (r, g, b) = bulb.color
        canvas.with {
            canvas.translate(bulb.x, bulb.y)
            canvas.rotate(bulb.angle)
            canvas.fill(Self.bulbSocket, Self.bulbSocketColor)
            let shade = 0.35 + 0.65 * on
            canvas.fill(Self.bulbShape, RGBA(r * shade, g * shade, b * shade).opacity(0.6 + 0.4 * on))
            if on > 0.05 {
                canvas.fill(Self.bulbShape, radial: [(RGBA.white.opacity(0.9 * on), 0), (RGBA(r, g, b).opacity(0), 0.7)],
                            center: CGPoint(x: -0.6, y: -8.2), endRadius: 4.4)
            }
        }
    }

    /// The bulb's halo: a soft radial glow centred on the glass, growing with brightness past 1.
    private func drawBulbGlow(_ bulb: Bulb, in canvas: DockHolidayCanvas) {
        let on = min(1, bulb.brightness)
        guard on > 0.03 else { return }
        let (r, g, b) = bulb.color
        let color = RGBA(r, g, b)
        let cx = bulb.x + sin(bulb.angle) * 7.4, cy = bulb.y - cos(bulb.angle) * 7.4
        let radius = 15 + 9 * bulb.brightness
        // Every stop scales with `on`, so one glow image per colour serves all brightnesses.
        canvas.glow([(color.opacity(0.8), 0), (color.opacity(0.25), 0.35), (color.opacity(0), 1)],
                    center: CGPoint(x: cx, y: cy), radius: radius, alpha: on)
    }

    // MARK: Power end

    /// A small white Schuko outlet beside the dock.
    private func drawOutlet(in canvas: DockHolidayCanvas) {
        let so = outlet
        canvas.with {
            canvas.shadow(RGBA.black.opacity(0.35), radius: 2, y: 1.5)
            canvas.fill(Path(roundedRect: CGRect(x: so.x - 11, y: so.y - 11, width: 22, height: 22), cornerRadius: 5.5),
                        RGBA(0.925, 0.937, 0.957))
        }
        canvas.fill(Self.circle(so, 7.6), RGBA(0.831, 0.851, 0.882))
        canvas.fill(Self.circle(so, 6.6), RGBA(0.765, 0.788, 0.827))
        var holes = Self.circle(CGPoint(x: so.x - 3.1, y: so.y), 1.15)
        holes.addPath(Self.circle(CGPoint(x: so.x + 3.1, y: so.y), 1.15))
        canvas.fill(holes, RGBA(0.29, 0.314, 0.353))
        var clips = Path(CGRect(x: so.x - 0.6, y: so.y - 7.4, width: 1.2, height: 2))
        clips.addRect(CGRect(x: so.x - 0.6, y: so.y + 5.4, width: 1.2, height: 2))
        canvas.fill(clips, RGBA(0.667, 0.698, 0.741))
    }

    /// The pigtail's direction at the controller, in radians.
    private var controllerAngle: CGFloat {
        let k = Style.controllerIndex
        return atan2(pig[k + 1].y - pig[k].y, pig[k + 1].x - pig[k].x)
    }

    /// The inline controller. Its LED shows the current pattern and goes grey without power.
    private func drawController(in canvas: DockHolidayCanvas, led: (CGFloat, CGFloat, CGFloat), angle: CGFloat) {
        let center = controllerCenter
        canvas.with {
            canvas.translate(center.x, center.y)
            canvas.rotate(angle)
            canvas.fill(Self.controllerBody, RGBA(0.133, 0.149, 0.173))
            canvas.stroke(Self.controllerBody, RGBA.white.opacity(0.18), lineWidth: 0.6)
            canvas.fill(Self.controllerLED, Self.color(led))
            canvas.fill(Self.controllerButton, RGBA(0.227, 0.247, 0.282))
        }
    }

    private func ledColor(_ mode: Mode) -> (CGFloat, CGFloat, CGFloat) {
        guard powered else { return (70 / 255, 74 / 255, 82 / 255) }
        switch mode {
        case .steady: return (1, 210 / 255, 140 / 255)
        case .twinkle: return (120 / 255, 200 / 255, 1)
        case .chase: return (120 / 255, 1, 150 / 255)
        case .glow: return (1, 120 / 255, 200 / 255)
        }
    }

    /// The plug: a round face in the outlet while powered, otherwise a Schuko plug on the cable's
    /// end, pointing along it.
    private func drawPlug(in canvas: DockHolidayCanvas) {
        let last = Style.pigLinks - 1
        if powered {
            let so = outlet
            canvas.with {
                canvas.shadow(RGBA.black.opacity(0.3), radius: 1.5, y: 1)
                // A gradient fills through a clip, which would clip its shadow too; a layer casts it whole.
                let reach = DockHolidayCanvas.shadowReach(radius: 1.5, y: 1)
                canvas.layer(in: CGRect(x: so.x - 6.2, y: so.y - 6.2, width: 12.4, height: 12.4).insetBy(dx: -reach, dy: -reach)) {
                    canvas.fill(Self.circle(so, 6.2), radial: DockHolidayCanvas.stops(.white, RGBA(0.812, 0.835, 0.871)),
                                center: CGPoint(x: so.x - 1.5, y: so.y - 1.5), startRadius: 1, endRadius: 8)
                }
            }
            canvas.fill(Self.circle(so, 1.4), Self.cableColor)
            return
        }
        let e = pig[last], f = pig[last - 1]
        let transform = CGAffineTransform(translationX: e.x, y: e.y).rotated(by: atan2(e.y - f.y, e.x - f.x))
        canvas.fill(Self.plugPins.applying(transform), RGBA(0.604, 0.635, 0.678))
        let body = Self.plugBody.applying(transform)
        let start = CGPoint(x: 0, y: -6).applying(transform), end = CGPoint(x: 0, y: 6).applying(transform)
        canvas.with {
            canvas.shadow(RGBA.black.opacity(0.35), radius: 1.5, y: 1)
            let reach = DockHolidayCanvas.shadowReach(radius: 1.5, y: 1)
            canvas.layer(in: body.boundingRect.insetBy(dx: -reach, dy: -reach)) {
                canvas.fill(body, linear: DockHolidayCanvas.stops(.white, RGBA(0.788, 0.816, 0.855)), from: start, to: end)
            }
        }
    }

    // MARK: Sparks

    private func drawSparks(in canvas: DockHolidayCanvas, time: Double) {
        guard !sparks.isEmpty else { return }
        let (r, g, b) = Self.sparkColor
        let color = RGBA(r, g, b)
        for spark in sparks {
            let flash = pow(abs(cos(CGFloat(time) * spark.speed + spark.phase)), 8)
            let alpha = (1 - spark.life / spark.max) * (0.35 + 0.65 * flash)
            canvas.fill(Path(CGRect(x: spark.x - 0.5, y: spark.y - 0.5, width: 1, height: 1)), color.opacity(alpha))
            guard flash > 0.8 else { continue }
            let size: CGFloat = 3.5
            let transform = CGAffineTransform(translationX: spark.x, y: spark.y).rotated(by: spark.phase).scaledBy(x: size, y: size)
            canvas.fill(Self.star.applying(transform), color.opacity(alpha))
            canvas.fill(Self.circle(CGPoint(x: spark.x, y: spark.y), max(0.5, size * 0.12)), RGBA.white.opacity(alpha))
        }
    }

    // MARK: Helpers

    /// A smooth curve through the points' midpoints, the mockup's quadratic-midpoint spline.
    private static func smoothPath(_ nodes: [Node]) -> Path {
        var path = Path()
        let n = nodes.count
        guard n >= 2 else { return path }
        path.move(to: nodes[0].point)
        if n > 2 {
            for k in 1..<n - 1 {
                let mid = CGPoint(x: (nodes[k].x + nodes[k + 1].x) / 2, y: (nodes[k].y + nodes[k + 1].y) / 2)
                path.addQuadCurve(to: mid, control: nodes[k].point)
            }
        }
        path.addLine(to: nodes[n - 1].point)
        return path
    }

    private static func ropeLength(_ nodes: [Node]) -> CGFloat {
        var total: CGFloat = 0
        for k in 1..<nodes.count { total += distance(nodes[k].point, nodes[k - 1].point) }
        return total
    }

    /// The surface closest to canvas `x` horizontally; zero when `x` is over it.
    private static func nearestSurface(_ surfaces: [CGRect], x: CGFloat) -> CGRect? {
        var best: CGRect?
        var bestDistance = CGFloat.infinity
        for surface in surfaces {
            let d = x < surface.minX ? surface.minX - x : (x > surface.maxX ? x - surface.maxX : 0)
            if d < bestDistance { bestDistance = d; best = surface }
        }
        return best
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private static func color(_ rgb: (CGFloat, CGFloat, CGFloat)) -> RGBA {
        RGBA(rgb.0, rgb.1, rgb.2)
    }
}
