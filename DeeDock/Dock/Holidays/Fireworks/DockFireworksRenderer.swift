import SwiftUI

/// Draws one frame of a ``DockFireworksField`` into a Canvas. Holds no state of its own.
///
/// Everything is drawn with `.plusLighter`, so overlapping light adds up as in the mockup's
/// `lighter` composite. Order follows the mockup: rocket heads, flashes, sparks, then blooms.
/// Sparks with a trail are one stroked polyline each; heads are plain circles. A few hundred
/// sparks per frame stay cheap this way.
struct DockFireworksRenderer {
    let field: DockFireworksField

    func draw(in context: inout GraphicsContext) {
        context.blendMode = .plusLighter
        drawRockets(in: &context)
        drawFlashes(in: &context)
        drawSparks(in: &context)
        drawBlooms(in: &context)
    }

    private func drawRockets(in context: inout GraphicsContext) {
        let head = Color(red: 1, green: 243 / 255, blue: 208 / 255).opacity(0.95)
        for rocket in field.rockets where rocket.age >= 0 {
            context.fill(circle(rocket.position, radius: 1.6), with: .color(head))
        }
    }

    private func drawFlashes(in context: inout GraphicsContext) {
        for flash in field.flashes {
            let fade = pow(1 - flash.age / 0.6, 2)
            glow(at: flash.center, radius: 280, color: flash.color, alpha: 0.2 * fade, in: &context)
            if flash.age < 0.18 {
                glow(at: flash.center, radius: 36, color: .white, alpha: 0.85 * (1 - flash.age / 0.18), in: &context)
            }
        }
    }

    private func drawSparks(in context: inout GraphicsContext) {
        let round = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
        for spark in field.sparks {
            let alpha = field.alpha(of: spark)
            guard alpha > 0.01 else { continue }
            if spark.trail.count >= 2 {
                var style = round
                style.lineWidth = spark.size
                context.stroke(Path { $0.addLines(spark.trail) }, with: .color(color(spark.color, alpha * 0.75)), style: style)
            }
            context.fill(circle(spark.position, radius: spark.size * 0.85), with: .color(color(spark.color.head, alpha)))
        }
    }

    private func drawBlooms(in context: inout GraphicsContext) {
        for bloom in field.blooms {
            let swell = sin(.pi * bloom.age / 0.8)
            let tint: DockFireworksColor
            switch bloom.tint {
            case .rainbow: tint = .bytes(255, 220, 160)
            case .rgb(let r, let g, let b): tint = DockFireworksColor(r, g, b)
            }
            glow(at: bloom.center, radius: 46, color: tint, alpha: 0.55 * swell, in: &context)
        }
    }

    /// A radial glow from `color` at `alpha` in the centre to clear at `radius`.
    private func glow(at center: CGPoint, radius: CGFloat, color tint: DockFireworksColor, alpha: CGFloat,
                      in context: inout GraphicsContext) {
        guard alpha > 0.002 else { return }
        let gradient = Gradient(colors: [color(tint, alpha), color(tint, 0)])
        context.fill(circle(center, radius: radius),
                     with: .radialGradient(gradient, center: center, startRadius: 0, endRadius: radius))
    }

    private func circle(_ center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private func color(_ tint: DockFireworksColor, _ alpha: CGFloat) -> Color {
        Color(red: tint.r, green: tint.g, blue: tint.b).opacity(alpha)
    }
}
