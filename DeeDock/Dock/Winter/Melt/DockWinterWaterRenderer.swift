import SwiftUI

/// Draws a ``DockWinterWater`` into the dock canvas in two passes: what sits on the glass (wet
/// trails, running and frozen beads) below the snow cap, and what hangs or falls off it (drops,
/// icicles, slush, splashes, steam) above. Stateless; everything comes in.
struct DockWinterWaterRenderer {
    let water: DockWinterWater
    let surfaces: [CGRect]
    let cornerRadius: CGFloat
    let dark: Bool

    private var waterColor: Color { Color(red: 0.69, green: 0.82, blue: 0.96) }
    private var shade: Color { Color(red: 0.02, green: 0.07, blue: 0.18) }
    /// White rims vanish on light glass; there a cool dark rim keeps a drop readable.
    private var rim: Color { dark ? .white.opacity(0.4) : Color(red: 0.2, green: 0.3, blue: 0.45).opacity(0.4) }

    /// Trails and beads on the glass, clipped to each surface.
    func drawOnGlass(in context: inout GraphicsContext) {
        guard !water.drops.isEmpty else { return }
        for (index, surface) in surfaces.enumerated() where surface.width > 1 {
            let radius = min(cornerRadius, min(surface.width, surface.height) / 2)
            context.drawLayer { glass in
                glass.clip(to: RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: surface))
                for drop in water.drops where drop.surface == index && drop.phase != .falling {
                    drawTrail(drop, surface: surface, in: &glass)
                    guard let point = water.position(of: drop, surfaces: surfaces) else { continue }
                    switch drop.phase {
                    case .sliding: bead(point, radius: drop.radius, in: &glass)
                    case .frozen: frozenBead(point, radius: drop.radius, in: &glass)
                    default: break
                    }
                }
            }
        }
    }

    /// Drops and icicles under the glass's bottom edge, falling water and slush, splashes, and steam.
    func drawOffGlass(in context: inout GraphicsContext) {
        for wisp in water.wisps {
            let alpha = 0.16 * sin(.pi * wisp.age / wisp.life)
            let rect = CGRect(x: wisp.x - wisp.radius, y: wisp.y - wisp.radius, width: wisp.radius * 2, height: wisp.radius * 2)
            context.fill(Path(ellipseIn: rect), with: .radialGradient(
                Gradient(colors: [Color(red: 0.9, green: 0.93, blue: 0.98).opacity(alpha), .clear]),
                center: CGPoint(x: wisp.x, y: wisp.y), startRadius: 0, endRadius: wisp.radius))
        }
        for drop in water.drops {
            switch drop.phase {
            case .hanging, .icicle:
                guard let point = water.position(of: drop, surfaces: surfaces) else { continue }
                if drop.phase == .hanging { hanging(point, radius: drop.radius, in: &context) }
                if drop.icicle > 0.3 {
                    icicle(point, radius: drop.radius, length: drop.icicle, alpha: drop.phase == .icicle ? 1 : 0.6, in: &context)
                }
            case .falling where drop.slush:
                let rect = CGRect(x: drop.x - drop.radius * 1.2, y: drop.y - drop.radius * 0.9,
                                  width: drop.radius * 2.4, height: drop.radius * 1.8)
                context.fill(Path(ellipseIn: rect), with: .color(Color(red: 0.84, green: 0.89, blue: 0.96).opacity(0.92)))
                context.fill(Path(CGRect(x: drop.x - drop.radius * 0.5, y: drop.y - drop.radius * 0.5, width: 1.2, height: 1.2)),
                             with: .color(.white.opacity(0.9)))
            case .falling:
                bead(CGPoint(x: drop.x, y: drop.y), radius: drop.radius * 0.85, stretch: min(2.2, 1 + drop.vy / 380), in: &context)
            default:
                break
            }
        }
        for spark in water.sparks {
            context.fill(Path(CGRect(x: spark.x, y: spark.y, width: 1.2, height: 1.2)),
                         with: .color(Color(red: 0.78, green: 0.88, blue: 1).opacity(0.8 * (1 - spark.age / spark.life))))
        }
    }

    // MARK: Pieces

    private func drawTrail(_ drop: DockWinterWater.Drop, surface: CGRect, in context: inout GraphicsContext) {
        guard drop.trail.count > 1, water.gaps.indices.contains(drop.surface),
              water.gaps[drop.surface].indices.contains(drop.gap) else { return }
        let center = water.gaps[drop.surface][drop.gap]
        let frozen = drop.phase == .frozen || drop.phase == .icicle || (drop.phase == .trail && water.frozen)
        let width = max(0.6, drop.radius * 0.8)
        for (from, to) in zip(drop.trail, drop.trail.dropFirst()) {
            let alpha = frozen ? 0.32 : 0.22 * (1 - to.age / DockWinterWater.trailLife)
            var segment = Path()
            segment.move(to: CGPoint(x: center + from.dx, y: surface.minY + from.y))
            segment.addLine(to: CGPoint(x: center + to.dx, y: surface.minY + to.y))
            let color = frozen ? Color(red: 0.92, green: 0.96, blue: 1) : Color(red: 0.75, green: 0.84, blue: 0.96)
            context.stroke(segment, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }

    /// A water bead: clear body darker toward the bottom, a rim, and a bright highlight up left.
    private func bead(_ center: CGPoint, radius: CGFloat, stretch: CGFloat = 1, in context: inout GraphicsContext) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius * stretch, width: radius * 2, height: radius * 2 * stretch)
        let shape = Path(ellipseIn: rect)
        let opacity: Double = dark ? 1 : 1.3
        context.fill(shape, with: .linearGradient(
            Gradient(stops: [.init(color: waterColor.opacity(0.22 * opacity), location: 0),
                             .init(color: waterColor.opacity(0.34 * opacity), location: 0.55),
                             .init(color: shade.opacity(0.45), location: 1)]),
            startPoint: CGPoint(x: center.x, y: rect.minY), endPoint: CGPoint(x: center.x, y: rect.maxY)))
        context.stroke(shape, with: .color(rim), lineWidth: 0.6)
        let glint = radius * 0.32
        context.fill(Path(ellipseIn: CGRect(x: center.x - radius * 0.32 - glint, y: center.y - radius * 0.35 * stretch - glint,
                                            width: glint * 2, height: glint * 2)),
                     with: .color(.white.opacity(0.9)))
    }

    private func frozenBead(_ center: CGPoint, radius: CGFloat, in context: inout GraphicsContext) {
        let r = radius * 0.95
        context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                     with: .color(Color(red: 0.92, green: 0.96, blue: 1).opacity(0.8)))
        if !dark {
            context.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                           with: .color(rim), lineWidth: 0.5)
        }
        let glint = r * 0.3
        context.fill(Path(ellipseIn: CGRect(x: center.x - r * 0.3 - glint, y: center.y - r * 0.3 - glint,
                                            width: glint * 2, height: glint * 2)), with: .color(.white))
    }

    /// A drop swelling under the edge: a short neck into a slightly long bead.
    private func hanging(_ edge: CGPoint, radius: CGFloat, in context: inout GraphicsContext) {
        let center = CGPoint(x: edge.x, y: edge.y + radius * 0.75)
        var neck = Path()
        neck.move(to: CGPoint(x: edge.x - radius * 0.7, y: edge.y - 0.5))
        neck.addLine(to: CGPoint(x: edge.x + radius * 0.7, y: edge.y - 0.5))
        neck.addLine(to: center)
        neck.closeSubpath()
        context.fill(neck, with: .color(waterColor.opacity(dark ? 0.4 : 0.5)))
        bead(center, radius: radius, stretch: 1.1, in: &context)
    }

    private func icicle(_ edge: CGPoint, radius: CGFloat, length: CGFloat, alpha: Double, in context: inout GraphicsContext) {
        let half = max(1.4, radius * 0.85)
        let tip = CGPoint(x: edge.x, y: edge.y + length)
        var shape = Path()
        shape.move(to: CGPoint(x: edge.x - half, y: edge.y - 0.5))
        shape.addQuadCurve(to: tip, control: CGPoint(x: edge.x - half * 0.3, y: edge.y + length * 0.5))
        shape.addQuadCurve(to: CGPoint(x: edge.x + half, y: edge.y - 0.5), control: CGPoint(x: edge.x + half * 0.3, y: edge.y + length * 0.5))
        shape.closeSubpath()
        context.fill(shape, with: .linearGradient(
            Gradient(colors: [Color(red: 0.94, green: 0.97, blue: 1).opacity(0.9 * alpha),
                              Color(red: 0.67, green: 0.82, blue: 0.98).opacity(0.55 * alpha)]),
            startPoint: edge, endPoint: tip))
        if !dark { context.stroke(shape, with: .color(rim.opacity(alpha)), lineWidth: 0.5) }
        var shine = Path()
        shine.move(to: CGPoint(x: edge.x - half * 0.35, y: edge.y + 1))
        shine.addLine(to: CGPoint(x: edge.x - half * 0.1, y: edge.y + length * 0.7))
        context.stroke(shine, with: .color(.white.opacity(0.7 * alpha)), lineWidth: 0.6)
    }
}
