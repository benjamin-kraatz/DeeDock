import SwiftUI

/// Draws one frame of a ``DockWinterField``'s snow into the dock canvas: the cap on each
/// surface's top edge, glints, falling flakes, and puffs, plus meltwater when the Mac runs hot.
/// Stateless; everything comes in.
/// Frost is drawn separately by ``DockWinterFrostLayer``, which skips snowfall-only frames.
struct DockWinterRenderer {
    let field: DockWinterField
    let surfaces: [CGRect]
    let cornerRadius: CGFloat
    let dark: Bool
    let animates: Bool

    func draw(in context: inout GraphicsContext) {
        let water = DockWinterWaterRenderer(water: field.water, surfaces: surfaces, cornerRadius: cornerRadius, dark: dark)
        // Water on the glass runs out from under the cap; drops and icicles hang below the glass.
        water.drawOnGlass(in: &context)
        for (index, surface) in surfaces.enumerated() where surface.width > 1 && index < field.drifts.count {
            let radius = min(cornerRadius, min(surface.width, surface.height) / 2)
            drawCap(field.drifts[index], surface: surface, index: index, radius: radius, in: &context)
        }
        water.drawOffGlass(in: &context)
        drawFlakes(in: &context)
    }

    /// A snow color, shifted toward wet, grayer blue as the snow warms.
    private func snow(_ dry: (Double, Double, Double), wet: (Double, Double, Double)) -> Color {
        let t = Double(field.wetness)
        return Color(red: dry.0 + (wet.0 - dry.0) * t, green: dry.1 + (wet.1 - dry.1) * t, blue: dry.2 + (wet.2 - dry.2) * t)
    }

    // MARK: Snow cap

    private func drawCap(_ drift: DockWinterDrift, surface: CGRect, index: Int, radius: CGFloat, in context: inout GraphicsContext) {
        let width = surface.width
        var top: [CGPoint] = [], bottom: [CGPoint] = []
        var hasSnow = false
        var x: CGFloat = 0
        while x <= width {
            let edge = DockWinterDrift.edgeY(x, width: width, radius: radius)
            let height = drift.height(x, width: width, radius: radius)
            if height > 0.2 { hasSnow = true }
            top.append(CGPoint(x: surface.minX + x, y: surface.minY + edge - height))
            bottom.append(CGPoint(x: surface.minX + x, y: surface.minY + edge + drift.overhang(x, width: width, radius: radius)))
            x += 1
        }
        guard hasSnow else { return }
        var body = Path()
        body.addLines(top)
        body.addLines(bottom.reversed())
        body.closeSubpath()

        // Contact shadow on the glass.
        context.drawLayer { shadow in
            shadow.addFilter(.blur(radius: 1.6))
            shadow.translateBy(x: 0, y: 1.6)
            shadow.fill(body, with: .color(dark ? Color(red: 0, green: 0.03, blue: 0.1).opacity(0.5)
                                                : Color(red: 0.2, green: 0.29, blue: 0.45).opacity(0.42)))
        }
        // The drift, with a soft cold glow on dark glass. Warm snow turns grayer and slightly
        // see-through, and its glow fades.
        let wet = Double(field.wetness)
        let gradient = Gradient(stops: [
            .init(color: snow((1, 1, 1), wet: (0.82, 0.88, 0.95)), location: 0),
            .init(color: dark ? snow((0.945, 0.965, 1), wet: (0.74, 0.82, 0.92)) : snow((0.933, 0.953, 0.984), wet: (0.72, 0.8, 0.9)),
                  location: 0.6),
            .init(color: dark ? snow((0.79, 0.85, 0.95), wet: (0.6, 0.7, 0.85)) : snow((0.765, 0.827, 0.918), wet: (0.56, 0.66, 0.8)),
                  location: 1),
        ])
        context.drawLayer { snow in
            snow.opacity = 1 - 0.12 * wet
            if dark { snow.addFilter(.shadow(color: Color(red: 0.86, green: 0.92, blue: 1).opacity(0.55 * (1 - 0.6 * wet)), radius: 5)) }
            snow.fill(body, with: .linearGradient(gradient, startPoint: CGPoint(x: 0, y: surface.minY - DockWinterStyle.capDepth - 2),
                                                  endPoint: CGPoint(x: 0, y: surface.minY + 4)))
        }
        if wet > 0.05 {
            // Wet snow catches a glossy line along its crest.
            var crest = Path()
            crest.addLines(top.map { CGPoint(x: $0.x, y: $0.y + 0.8) })
            context.stroke(crest, with: .color(.white.opacity(0.5 * wet)), lineWidth: 0.8)
        }
        // A cool underside so the cap reads as volume rather than a white line.
        context.drawLayer { underside in
            underside.clip(to: body)
            var line = Path()
            line.addLines(bottom.map { CGPoint(x: $0.x, y: $0.y - 0.5) })
            underside.stroke(line, with: .color(dark ? Color(red: 0.55, green: 0.67, blue: 0.86).opacity(0.7)
                                                     : Color(red: 0.47, green: 0.59, blue: 0.75).opacity(0.55)), lineWidth: 1)
        }
        if !dark {
            var outline = Path()
            outline.addLines(top)
            context.stroke(outline, with: .color(Color(red: 0.37, green: 0.47, blue: 0.63).opacity(0.45)), lineWidth: 0.6)
        }
        guard animates else { return }
        // Glints: brief sparkles at fixed spots in the drift.
        var random = DockWinterRandom(seed: 0x611_7700 &+ UInt64(index))
        let time = CGFloat(field.time)
        for _ in 0..<Int(width / 9) {
            let u = random.unit(), v = 0.25 + random.unit() * 0.5, phase = random.unit() * 6.28, speed = 0.6 + random.unit() * 1.6
            let x = u * width
            let height = drift.height(x, width: width, radius: radius)
            guard height >= 2 else { continue }
            // Wet snow stops sparkling.
            let alpha = pow(max(0, sin(time * speed + phase)), 14) * (1 - field.wetness)
            guard alpha >= 0.05 else { continue }
            let point = CGPoint(x: surface.minX + x, y: surface.minY + DockWinterDrift.edgeY(x, width: width, radius: radius) - height * v)
            context.fill(Path(CGRect(x: point.x - 0.5, y: point.y - 0.5, width: 1, height: 1)), with: .color(.white.opacity(alpha)))
            context.fill(Path(CGRect(x: point.x - 2, y: point.y - 0.25, width: 4, height: 0.5)), with: .color(.white.opacity(alpha * 0.35)))
            context.fill(Path(CGRect(x: point.x - 0.25, y: point.y - 2, width: 0.5, height: 4)), with: .color(.white.opacity(alpha * 0.35)))
        }
    }

    // MARK: Snowfall and puffs

    private func drawFlakes(in context: inout GraphicsContext) {
        let shade = Color(red: 0.35, green: 0.45, blue: 0.59)
        // Over warm snow, flakes thin out as if melting on the way down.
        let warmth = max(0.3, 1 - field.meltRate * 0.35)
        for flake in field.flakes {
            let alpha = DockWinterField.fadeIn(flake) * warmth
            guard alpha > 0.01 else { continue }
            dot(CGPoint(x: field.swayedX(flake), y: flake.y), radius: flake.radius, alpha: alpha, shade: shade, in: &context)
        }
        for puff in field.puffs {
            let alpha = (1 - puff.age / puff.life) * 0.95
            dot(CGPoint(x: puff.x, y: puff.y), radius: puff.radius, alpha: alpha, shade: shade, in: &context)
        }
    }

    private func dot(_ center: CGPoint, radius: CGFloat, alpha: CGFloat, shade: Color, in context: inout GraphicsContext) {
        if !dark {
            // White on a light wallpaper needs a faint cool edge to read.
            let rim = radius + 0.3
            context.fill(Path(ellipseIn: CGRect(x: center.x + 0.4 - rim, y: center.y + 0.5 - rim, width: rim * 2, height: rim * 2)),
                         with: .color(shade.opacity(alpha * 0.35)))
        }
        context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                     with: .color(.white.opacity(alpha)))
    }
}
