import CoreGraphics
import SwiftUI

/// Draws a ``DockWinterWater`` into the dock canvas with CoreGraphics, in two passes: what sits on
/// the glass (wet trails, running and frozen beads) below the snow cap, and what hangs or falls
/// off it (drops, icicles, slush, splashes, steam) above. Stateless; everything comes in.
///
/// Draws into a context with top-left canvas user space; see ``DockWinterGraphics``.
nonisolated struct DockWinterWaterRenderer {
    typealias RGBA = DockWinterGraphics.RGBA

    let water: DockWinterWater
    let surfaces: [CGRect]
    let cornerRadius: CGFloat
    let dark: Bool

    private var waterColor: RGBA { RGBA(0.69, 0.82, 0.96) }
    private var shade: RGBA { RGBA(0.02, 0.07, 0.18) }
    /// White rims vanish on light glass; there a cool dark rim keeps a drop readable.
    private var rim: RGBA { dark ? RGBA.white.opacity(0.4) : RGBA(0.2, 0.3, 0.45).opacity(0.4) }

    /// Whether ``drawOnGlass(in:)`` draws anything.
    var hasWaterOnGlass: Bool { !water.drops.isEmpty }

    /// Trails and beads on the glass, clipped to each surface.
    func drawOnGlass(in context: CGContext) {
        guard !water.drops.isEmpty else { return }
        for (index, surface) in surfaces.enumerated() where surface.width > 1 {
            let radius = min(cornerRadius, min(surface.width, surface.height) / 2)
            context.saveGState()
            // The tuned look clips to the glass's continuous-corner shape, which SwiftUI's path builds.
            context.addPath(RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: surface).cgPath)
            context.clip()
            for drop in water.drops where drop.surface == index && drop.phase != .falling {
                drawTrail(drop, surface: surface, in: context)
                guard let point = water.position(of: drop, surfaces: surfaces) else { continue }
                switch drop.phase {
                case .sliding: bead(point, radius: drop.radius, in: context)
                case .frozen: frozenBead(point, radius: drop.radius, in: context)
                default: break
                }
            }
            context.restoreGState()
        }
    }

    /// Drops and icicles under the glass's bottom edge, falling water and slush, splashes, and steam.
    func drawOffGlass(in context: CGContext) {
        for wisp in water.wisps {
            let alpha = 0.16 * sin(.pi * wisp.age / wisp.life)
            let rect = CGRect(x: wisp.x - wisp.radius, y: wisp.y - wisp.radius, width: wisp.radius * 2, height: wisp.radius * 2)
            let steam = RGBA(0.9, 0.93, 0.98)
            DockWinterGraphics.fillRadial(CGPath(ellipseIn: rect, transform: nil), [(steam.opacity(alpha), 0), (steam.opacity(0), 1)],
                                          center: CGPoint(x: wisp.x, y: wisp.y), startRadius: 0, endRadius: wisp.radius, in: context)
        }
        for drop in water.drops {
            switch drop.phase {
            case .hanging, .icicle:
                guard let point = water.position(of: drop, surfaces: surfaces) else { continue }
                if drop.phase == .hanging { hanging(point, radius: drop.radius, in: context) }
                if drop.icicle > 0.3 {
                    icicle(point, radius: drop.radius, length: drop.icicle, alpha: drop.phase == .icicle ? 1 : 0.6, in: context)
                }
            case .falling where drop.slush:
                let rect = CGRect(x: drop.x - drop.radius * 1.2, y: drop.y - drop.radius * 0.9,
                                  width: drop.radius * 2.4, height: drop.radius * 1.8)
                DockWinterGraphics.fillEllipse(in: rect, RGBA(0.84, 0.89, 0.96).opacity(0.92), in: context)
                DockWinterGraphics.fillRect(CGRect(x: drop.x - drop.radius * 0.5, y: drop.y - drop.radius * 0.5, width: 1.2, height: 1.2),
                                            RGBA.white.opacity(0.9), in: context)
            case .falling:
                bead(CGPoint(x: drop.x, y: drop.y), radius: drop.radius * 0.85, stretch: min(2.2, 1 + drop.vy / 380), in: context)
            default:
                break
            }
        }
        for spark in water.sparks {
            DockWinterGraphics.fillRect(CGRect(x: spark.x, y: spark.y, width: 1.2, height: 1.2),
                                        RGBA(0.78, 0.88, 1).opacity(0.8 * (1 - spark.age / spark.life)), in: context)
        }
    }

    // MARK: Pieces

    private func drawTrail(_ drop: DockWinterWater.Drop, surface: CGRect, in context: CGContext) {
        guard drop.trail.count > 1, water.gaps.indices.contains(drop.surface),
              water.gaps[drop.surface].indices.contains(drop.gap) else { return }
        let center = water.gaps[drop.surface][drop.gap]
        let frozen = drop.phase == .frozen || drop.phase == .icicle || (drop.phase == .trail && water.frozen)
        let width = max(0.6, drop.radius * 0.8)
        for (from, to) in zip(drop.trail, drop.trail.dropFirst()) {
            let alpha = frozen ? 0.32 : 0.22 * (1 - to.age / DockWinterWater.trailLife)
            let segment = CGMutablePath()
            segment.move(to: CGPoint(x: center + from.dx, y: surface.minY + from.y))
            segment.addLine(to: CGPoint(x: center + to.dx, y: surface.minY + to.y))
            let color = frozen ? RGBA(0.92, 0.96, 1) : RGBA(0.75, 0.84, 0.96)
            DockWinterGraphics.stroke(segment, color.opacity(alpha), lineWidth: width, lineCap: .round, in: context)
        }
    }

    /// A water bead: clear body darker toward the bottom, a rim, and a bright highlight up left.
    private func bead(_ center: CGPoint, radius: CGFloat, stretch: CGFloat = 1, in context: CGContext) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius * stretch, width: radius * 2, height: radius * 2 * stretch)
        let shape = CGPath(ellipseIn: rect, transform: nil)
        let opacity: CGFloat = dark ? 1 : 1.3
        DockWinterGraphics.fillLinear(shape, [(waterColor.opacity(0.22 * opacity), 0), (waterColor.opacity(0.34 * opacity), 0.55),
                                              (shade.opacity(0.45), 1)],
                                      from: CGPoint(x: center.x, y: rect.minY), to: CGPoint(x: center.x, y: rect.maxY), in: context)
        DockWinterGraphics.stroke(shape, rim, lineWidth: 0.6, in: context)
        let glint = radius * 0.32
        DockWinterGraphics.fillEllipse(in: CGRect(x: center.x - radius * 0.32 - glint, y: center.y - radius * 0.35 * stretch - glint,
                                                  width: glint * 2, height: glint * 2),
                                       RGBA.white.opacity(0.9), in: context)
    }

    private func frozenBead(_ center: CGPoint, radius: CGFloat, in context: CGContext) {
        let r = radius * 0.95
        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        DockWinterGraphics.fillEllipse(in: rect, RGBA(0.92, 0.96, 1).opacity(0.8), in: context)
        if !dark {
            DockWinterGraphics.stroke(CGPath(ellipseIn: rect, transform: nil), rim, lineWidth: 0.5, in: context)
        }
        let glint = r * 0.3
        DockWinterGraphics.fillEllipse(in: CGRect(x: center.x - r * 0.3 - glint, y: center.y - r * 0.3 - glint,
                                                  width: glint * 2, height: glint * 2), .white, in: context)
    }

    /// A drop swelling under the edge: a short neck into a slightly long bead.
    private func hanging(_ edge: CGPoint, radius: CGFloat, in context: CGContext) {
        let center = CGPoint(x: edge.x, y: edge.y + radius * 0.75)
        let neck = CGMutablePath()
        neck.move(to: CGPoint(x: edge.x - radius * 0.7, y: edge.y - 0.5))
        neck.addLine(to: CGPoint(x: edge.x + radius * 0.7, y: edge.y - 0.5))
        neck.addLine(to: center)
        neck.closeSubpath()
        DockWinterGraphics.fill(neck, waterColor.opacity(dark ? 0.4 : 0.5), in: context)
        bead(center, radius: radius, stretch: 1.1, in: context)
    }

    private func icicle(_ edge: CGPoint, radius: CGFloat, length: CGFloat, alpha: CGFloat, in context: CGContext) {
        let half = max(1.4, radius * 0.85)
        let tip = CGPoint(x: edge.x, y: edge.y + length)
        let shape = CGMutablePath()
        shape.move(to: CGPoint(x: edge.x - half, y: edge.y - 0.5))
        shape.addQuadCurve(to: tip, control: CGPoint(x: edge.x - half * 0.3, y: edge.y + length * 0.5))
        shape.addQuadCurve(to: CGPoint(x: edge.x + half, y: edge.y - 0.5), control: CGPoint(x: edge.x + half * 0.3, y: edge.y + length * 0.5))
        shape.closeSubpath()
        DockWinterGraphics.fillLinear(shape, [(RGBA(0.94, 0.97, 1).opacity(0.9 * alpha), 0), (RGBA(0.67, 0.82, 0.98).opacity(0.55 * alpha), 1)],
                                      from: edge, to: tip, in: context)
        if !dark { DockWinterGraphics.stroke(shape, rim.opacity(alpha), lineWidth: 0.5, in: context) }
        let shine = CGMutablePath()
        shine.move(to: CGPoint(x: edge.x - half * 0.35, y: edge.y + 1))
        shine.addLine(to: CGPoint(x: edge.x - half * 0.1, y: edge.y + length * 0.7))
        DockWinterGraphics.stroke(shine, RGBA.white.opacity(0.7 * alpha), lineWidth: 0.6, in: context)
    }
}
