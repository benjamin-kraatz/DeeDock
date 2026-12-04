import SwiftUI

/// Frost grown into each glass surface's corners, with the pointer's melted patch cut out.
///
/// Equatable on everything it draws, so the many frames that only move snowflakes skip it; it
/// redraws only while the glass resizes, the frost grows, or a melt opens or refreezes.
struct DockWinterFrostLayer: View, Equatable {
    let surfaces: [CGRect]
    /// Each surface's width at rest, so magnification does not regrow the frost.
    let restingWidths: [CGFloat]
    let melts: [DockWinterField.Melt]
    /// Frost growth, 0 to 1.
    let creep: CGFloat
    let cornerRadius: CGFloat
    let dark: Bool
    let displayScale: CGFloat

    var body: some View {
        Canvas { context, _ in
            for (index, surface) in surfaces.enumerated() where surface.width > 1 {
                drawFrost(surface, index: index, radius: min(cornerRadius, min(surface.width, surface.height) / 2), in: &context)
            }
        }
    }

    private func drawFrost(_ surface: CGRect, index: Int, radius: CGFloat, in context: inout GraphicsContext) {
        let restingWidth = index < restingWidths.count ? restingWidths[index] : surface.width
        let creep = 1 - pow(1 - self.creep, 3)
        let melt = index < melts.count ? melts[index] : DockWinterField.Melt()
        context.drawLayer { layer in
            layer.clip(to: RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: surface))
            for (cornerIndex, corner) in DockWinterFrostArtwork.Corner.allCases.enumerated() {
                let reach = DockWinterFrostArtwork.reach(corner, restingWidth: restingWidth)
                let seed = 9000 &+ UInt64(index) &* 31 &+ UInt64(cornerIndex) &* 7
                guard let image = DockWinterFrostArtwork.image(reach: reach, seed: seed, dark: dark, scale: displayScale)
                else { continue }
                let side = CGFloat(image.width) / max(1, displayScale)
                layer.drawLayer { corners in
                    // Each bitmap holds its corner at the top-left; mirror it into place.
                    switch corner {
                    case .topLeading: corners.translateBy(x: surface.minX, y: surface.minY)
                    case .topTrailing: corners.translateBy(x: surface.maxX, y: surface.minY); corners.scaleBy(x: -1, y: 1)
                    case .bottomLeading: corners.translateBy(x: surface.minX, y: surface.maxY); corners.scaleBy(x: 1, y: -1)
                    case .bottomTrailing: corners.translateBy(x: surface.maxX, y: surface.maxY); corners.scaleBy(x: -1, y: -1)
                    }
                    let bounds = CGRect(x: 0, y: 0, width: side, height: side)
                    corners.draw(Image(decorative: image, scale: displayScale), in: bounds)
                    if creep < 1 {
                        // Growing in: keep only a soft disc around the corner that widens with creep.
                        corners.blendMode = .destinationIn
                        corners.fill(Path(bounds), with: .radialGradient(
                            Gradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.78),
                                             .init(color: .clear, location: 1)]),
                            center: .zero, startRadius: 0, endRadius: max(1, side * 1.25 * creep)))
                    }
                }
            }
            if melt.amount > 0.01 {
                let center = CGPoint(x: surface.minX + melt.center.x, y: surface.minY + melt.center.y)
                layer.blendMode = .destinationOut
                layer.fill(Path(surface), with: .radialGradient(
                    Gradient(stops: [.init(color: .black.opacity(melt.amount), location: 0),
                                     .init(color: .black.opacity(melt.amount * 0.6), location: 0.55),
                                     .init(color: .clear, location: 1)]),
                    center: center, startRadius: 0, endRadius: DockWinterStyle.meltRadius))
            }
        }
    }
}
