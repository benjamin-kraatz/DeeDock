import SwiftUI

/// Advent candles on a fir sprig at the trailing end of the dock, from the first Advent Sunday to
/// 23 December. One more candle burns each Advent Sunday.
///
/// Flames lean with the pointer's horizontal speed within 100 pt. A pass faster than 900 pt/s
/// within 55 pt blows a flame out; it smokes, then relights after 2.6 s with a few sparks.
/// Values come from `docs/mockups/dokk-holidays.html`; lengths are for a 48 pt icon and scale
/// with ``DockHolidayFrame/scale``.
struct DockHolidayCandles {
    private struct Candle {
        /// Offset from the sprig's centre, and height, for a 48 pt icon.
        let dx: CGFloat
        let height: CGFloat
        let phase: Double
        var wind: CGFloat = 0
        /// When the flame was blown out, or nil while it burns.
        var outSince: Double?
        var smoke: [Smoke] = []
    }

    private struct Smoke {
        var x: CGFloat
        var y: CGFloat
        var age: CGFloat
        let phase: CGFloat
    }

    private struct Needle {
        let x: CGFloat
        let length: CGFloat
        let angle: CGFloat
        let color: Color
    }

    private var candles: [Candle] = [(-33, 17), (-11, 20), (11, 23), (33, 25)].enumerated().map { index, spec in
        Candle(dx: spec.0, height: spec.1, phase: Double(index) * 1.7 + 0.4)
    }
    private var random = DockWinterRandom(seed: 0xAD7E_17)
    /// Candles lit today, 0 to 4.
    private var lit = 0
    /// The sprig's centre on the canvas, and the surface it lies on, from the last step.
    private var center: CGFloat = 0
    private var surface = 0

    /// Whether every flame burns and no smoke is left, so only the flicker still needs frames.
    var isQuiet: Bool { candles.allSatisfy { $0.outSince == nil && $0.smoke.isEmpty } }

    /// Steps the flames and smoke.
    /// - Returns: Canvas points where a flame relit this frame, for the glitter sparks.
    mutating func step(_ frame: DockHolidayFrame, lit: Int) -> [CGPoint] {
        self.lit = lit
        guard let last = frame.surfaces.indices.last else { return [] }
        surface = last
        let glass = frame.surfaces[last]
        center = glass.maxX - min(66 * frame.scale, glass.width * 0.4)
        var relit: [CGPoint] = []
        for index in candles.indices {
            var candle = candles[index]
            let x = center + candle.dx * frame.scale
            let flameY = baseY(frame, x: x) - 2.5 - candle.height * frame.scale - 2.4
            var wind: CGFloat = 0
            if index < lit, frame.animates, let pointer = frame.pointer {
                let distance = hypot(pointer.x - x, pointer.y - flameY)
                if distance < 100 {
                    wind = frame.pointerVelocity.dx * (1 - distance / 100) / 450
                    if candle.outSince == nil, distance < 55, abs(frame.pointerVelocity.dx) > 900 { candle.outSince = frame.time }
                }
            }
            candle.wind += (min(1.2, max(-1.2, wind)) - candle.wind) * min(1, frame.dt * 6)
            if let out = candle.outSince {
                let age = frame.time - out
                if age < 1.3, random.unit() < frame.dt * 14 {
                    candle.smoke.append(Smoke(x: x, y: flameY, age: 0, phase: random.unit() * 6))
                }
                if age > 2.6 {
                    candle.outSince = nil
                    relit.append(CGPoint(x: x, y: flameY))
                }
            }
            for k in candle.smoke.indices.reversed() {
                candle.smoke[k].age += frame.dt
                if candle.smoke[k].age > 1.8 { candle.smoke.remove(at: k); continue }
                candle.smoke[k].y -= 16 * frame.dt
                candle.smoke[k].x += sin(candle.smoke[k].age * 3 + candle.smoke[k].phase) * 8 * frame.dt
            }
            if !frame.animates { candle.outSince = nil; candle.smoke.removeAll(); candle.wind = 0 }
            candles[index] = candle
        }
        return relit
    }

    /// The top of whatever the sprig lies on at canvas `x`: the snow, or the glass.
    private func baseY(_ frame: DockHolidayFrame, x: CGFloat) -> CGFloat {
        let index = frame.surfaceIndex(atX: x) ?? surface
        return frame.snowTop(atX: x, surface: index) + 1
    }

    // MARK: Drawing

    func draw(in context: inout GraphicsContext, frame: DockHolidayFrame) {
        guard frame.surfaces.indices.contains(surface) else { return }
        let scale = frame.scale
        let glass = frame.surfaces[surface]
        if lit > 0 {
            var glow = context
            glow.blendMode = .plusLighter
            let alpha = 0.16 * Double(lit) / 4 + 0.08
            let origin = CGPoint(x: center, y: glass.minY + 14)
            glow.fill(Path(CGRect(x: center - 110, y: glass.minY - 100, width: 220, height: 220)),
                      with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.667, blue: 0.314).opacity(alpha),
                                                              Color(red: 1, green: 0.667, blue: 0.314).opacity(0)]),
                                            center: origin, startRadius: 0, endRadius: 110))
        }
        drawSprig(in: &context, frame: frame)
        var bodies = context
        bodies.addFilter(.shadow(color: .black.opacity(0.35), radius: 1.5, x: 0, y: 1))
        bodies.drawLayer { layer in
            for (index, candle) in candles.enumerated() {
                let x = center + candle.dx * scale
                let base = baseY(frame, x: x) - 2.5
                let height = candle.height * scale, width = 7 * scale, top = base - height
                let body = Path(roundedRect: CGRect(x: x - width / 2, y: top, width: width, height: height),
                                cornerSize: CGSize(width: 1.6, height: 1.6))
                layer.fill(body, with: .linearGradient(Gradient(stops: [
                    .init(color: Color(red: 0.490, green: 0.059, blue: 0.094), location: 0),
                    .init(color: Color(red: 0.816, green: 0.165, blue: 0.212), location: 0.35),
                    .init(color: Color(red: 0.878, green: 0.255, blue: 0.290), location: 0.6),
                    .init(color: Color(red: 0.525, green: 0.071, blue: 0.106), location: 1),
                ]), startPoint: CGPoint(x: x - width / 2, y: 0), endPoint: CGPoint(x: x + width / 2, y: 0)))
                layer.fill(Path(ellipseIn: CGRect(x: x - width / 2 + 0.4, y: top - 0.5, width: width - 0.8, height: 2.2)),
                           with: .color(Color(red: 0.933, green: 0.353, blue: 0.384)))
                // Wax runs down two of the candles.
                if index == 1 || index == 3 {
                    layer.fill(Path(roundedRect: CGRect(x: x + width / 2 - 2.2, y: top, width: 1.8, height: 4 + CGFloat(index)),
                                    cornerSize: CGSize(width: 1, height: 1)),
                               with: .color(Color(red: 0.878, green: 0.255, blue: 0.290)))
                }
            }
        }
        for (index, candle) in candles.enumerated() {
            let x = center + candle.dx * scale
            let top = baseY(frame, x: x) - 2.5 - candle.height * scale
            var wick = Path()
            wick.move(to: CGPoint(x: x, y: top))
            wick.addLine(to: CGPoint(x: x + candle.wind * 0.6, y: top - 2.6))
            context.stroke(wick, with: .color(Color(red: 0.165, green: 0.102, blue: 0.071)), lineWidth: 1)
            if index < lit, candle.outSince == nil {
                drawFlame(in: &context, x: x, y: top - 2.4, candle: candle, frame: frame)
            }
            for puff in candle.smoke {
                let radius = 1 + puff.age * 3
                context.fill(Path(ellipseIn: CGRect(x: puff.x - radius, y: puff.y - radius, width: radius * 2, height: radius * 2)),
                             with: .color(Color(red: 0.667, green: 0.690, blue: 0.729).opacity(0.28 * (1 - puff.age / 1.8))))
            }
        }
    }

    private func drawSprig(in context: inout GraphicsContext, frame: DockHolidayFrame) {
        let scale = frame.scale
        var branch = Path()
        for step in stride(from: -54 as CGFloat, through: 52, by: 4) {
            let x = center + step * scale
            let point = CGPoint(x: x, y: baseY(frame, x: x) - 1.5)
            if step == -54 { branch.move(to: point) } else { branch.addLine(to: point) }
        }
        context.stroke(branch, with: .color(Color(red: 0.290, green: 0.188, blue: 0.125)),
                       style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        for group in Self.needles {
            var path = Path()
            for needle in group.needles {
                let x = center + needle.x * scale
                let y = baseY(frame, x: x) - 1.5
                let direction: CGFloat = needle.x < 0 ? -1 : 1
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + cos(needle.angle) * needle.length * direction * 0.7 * scale,
                                         y: y + sin(needle.angle) * needle.length * scale))
            }
            context.stroke(path, with: .color(group.color), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        }
        if frame.snowCap {
            var snow = Path()
            for flake in Self.snow {
                let x = center + flake.x * scale, y = baseY(frame, x: x) + flake.dy
                snow.addEllipse(in: CGRect(x: x - flake.r, y: y - flake.r, width: flake.r * 2, height: flake.r * 2))
            }
            context.fill(snow, with: .color(.white.opacity(0.85)))
        }
        for berry in [(-44 as CGFloat, -1.5 as CGFloat), (-40, 1), (45, -0.5), (41, -2.5)] {
            let x = center + berry.0 * scale, y = baseY(frame, x: x) - 2 + berry.1
            context.fill(Path(ellipseIn: CGRect(x: x - 2.3, y: y - 2.3, width: 4.6, height: 4.6)),
                         with: .color(Color(red: 0.784, green: 0.122, blue: 0.165)))
            context.fill(Path(ellipseIn: CGRect(x: x - 1.4, y: y - 1.5, width: 1.4, height: 1.4)), with: .color(.white.opacity(0.7)))
        }
    }

    private func drawFlame(in context: inout GraphicsContext, x: CGFloat, y: CGFloat, candle: Candle, frame: DockHolidayFrame) {
        let scale = frame.scale, t = frame.time
        let flicker = frame.animates ? 1 + 0.08 * sin(t * 17 + candle.phase) + 0.06 * sin(t * 7.7 + candle.phase * 1.3) : 1
        let height = 10 * scale * CGFloat(flicker)
        let lean = frame.animates ? min(1, max(-1, candle.wind)) * 0.9 + 0.05 * CGFloat(sin(t * 3.1 + candle.phase)) : 0
        let tip = CGPoint(x: x + lean * height * 0.8, y: y - height)

        var glow = context
        glow.blendMode = .plusLighter
        let glowCenter = CGPoint(x: x + lean * 3, y: y - height * 0.45)
        glow.fill(Path(CGRect(x: x - 30 * scale, y: y - 40 * scale, width: 60 * scale, height: 60 * scale)),
                  with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.706, blue: 0.314).opacity(0.55),
                                                          Color(red: 1, green: 0.588, blue: 0.235).opacity(0)]),
                                        center: glowCenter, startRadius: 0, endRadius: 26 * scale))
        var flame = Path()
        flame.move(to: CGPoint(x: x, y: y + 1))
        flame.addCurve(to: tip, control1: CGPoint(x: x - 3.2 * scale, y: y - 1),
                       control2: CGPoint(x: x - 2.6 * scale + lean * height * 0.3, y: y - height * 0.55))
        flame.addCurve(to: CGPoint(x: x, y: y + 1), control1: CGPoint(x: x + 2.6 * scale + lean * height * 0.3, y: y - height * 0.55),
                       control2: CGPoint(x: x + 3.2 * scale, y: y - 1))
        context.fill(flame, with: .linearGradient(Gradient(stops: [
            .init(color: Color(red: 0.471, green: 0.627, blue: 1).opacity(0.85), location: 0),
            .init(color: Color(red: 1, green: 0.973, blue: 0.878), location: 0.18),
            .init(color: Color(red: 1, green: 0.824, blue: 0.478), location: 0.55),
            .init(color: Color(red: 1, green: 0.549, blue: 0.157).opacity(0), location: 1),
        ]), startPoint: CGPoint(x: x, y: y), endPoint: tip))
    }

    /// The sprig's needles grouped by colour, so each colour strokes as one path. Seeded like the mockup.
    private static let needles: [(color: Color, needles: [Needle])] = {
        var random = DockWinterRandom(seed: 77)
        let colors = [Color(red: 0.122, green: 0.353, blue: 0.196), Color(red: 0.180, green: 0.478, blue: 0.271),
                      Color(red: 0.090, green: 0.290, blue: 0.161), Color(red: 0.227, green: 0.541, blue: 0.322)]
        var groups: [[Needle]] = Array(repeating: [], count: colors.count)
        for x in stride(from: -52 as CGFloat, through: 50, by: 2.4) {
            for side in [-1 as CGFloat, 1] {
                guard random.unit() >= 0.12 else { continue }
                let length = (side < 0 ? 5.5 : 3.5) + random.unit() * 4
                let angle = side * (0.45 + random.unit() * 0.6)
                let color = min(colors.count - 1, Int(random.unit() * 4))
                groups[color].append(Needle(x: x, length: length, angle: angle, color: colors[color]))
            }
        }
        return zip(colors, groups).map { ($0, $1) }
    }()

    /// Snow crumbs on the sprig, drawn while the winter cap shows.
    private static let snow: [(x: CGFloat, dy: CGFloat, r: CGFloat)] = {
        var random = DockWinterRandom(seed: 78)
        return (0..<26).map { _ in (-50 + random.unit() * 100, -2 - random.unit() * 4, 0.6 + random.unit() * 0.9) }
    }()
}
