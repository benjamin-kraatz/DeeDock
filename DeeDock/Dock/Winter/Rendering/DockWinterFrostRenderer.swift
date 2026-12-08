import CoreGraphics
import SwiftUI

/// Frost grown into each glass surface's corners, with the pointer's melted patch cut out, drawn
/// with CoreGraphics into a context with top-left canvas user space.
///
/// Equatable on everything it draws, so ``DockWinterLayerView`` redraws the frost layer only
/// while the glass resizes, the frost grows, or a melt opens or refreezes, never for a frame that
/// only moves snowflakes.
struct DockWinterFrostRenderer: Equatable {
    let surfaces: [CGRect]
    /// Each surface's width at rest, so magnification does not regrow the frost.
    let restingWidths: [CGFloat]
    let melts: [DockWinterField.Melt]
    /// Frost growth, 0 to 1.
    let creep: CGFloat
    let cornerRadius: CGFloat
    let dark: Bool
    /// Pixels per point of the frost bitmaps.
    let displayScale: CGFloat

    func draw(in context: CGContext) {
        for (index, surface) in surfaces.enumerated() where surface.width > 1 {
            drawFrost(surface, index: index, radius: min(cornerRadius, min(surface.width, surface.height) / 2), in: context)
        }
    }

    private func drawFrost(_ surface: CGRect, index: Int, radius: CGFloat, in context: CGContext) {
        let restingWidth = index < restingWidths.count ? restingWidths[index] : surface.width
        let creep = 1 - pow(1 - self.creep, 3)
        let melt = index < melts.count ? melts[index] : DockWinterField.Melt()
        context.saveGState()
        context.addPath(RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: surface).cgPath)
        context.clip()
        // One layer per surface, so the melt below cuts only this surface's frost.
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        for (cornerIndex, corner) in DockWinterFrostArtwork.Corner.allCases.enumerated() {
            let reach = DockWinterFrostArtwork.reach(corner, restingWidth: restingWidth)
            let seed = 9000 &+ UInt64(index) &* 31 &+ UInt64(cornerIndex) &* 7
            guard let image = DockWinterFrostArtwork.image(reach: reach, seed: seed, dark: dark, scale: displayScale)
            else { continue }
            let side = CGFloat(image.width) / max(1, displayScale)
            context.saveGState()
            // Each bitmap holds its corner at the top-left; mirror it into place.
            switch corner {
            case .topLeading: context.translateBy(x: surface.minX, y: surface.minY)
            case .topTrailing: context.translateBy(x: surface.maxX, y: surface.minY); context.scaleBy(x: -1, y: 1)
            case .bottomLeading: context.translateBy(x: surface.minX, y: surface.maxY); context.scaleBy(x: 1, y: -1)
            case .bottomTrailing: context.translateBy(x: surface.maxX, y: surface.maxY); context.scaleBy(x: -1, y: -1)
            }
            let bounds = CGRect(x: 0, y: 0, width: side, height: side)
            // A layer per corner, so growing in masks only this corner's bitmap.
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            DockWinterGraphics.drawImage(image, in: bounds, context: context)
            if creep < 1 {
                // Growing in: keep only a soft disc around the corner that widens with creep.
                context.setBlendMode(.destinationIn)
                DockWinterGraphics.fillRadial(CGPath(rect: bounds, transform: nil),
                                              [(.black, 0), (.black, 0.78), (DockWinterGraphics.RGBA.black.opacity(0), 1)],
                                              center: .zero, startRadius: 0, endRadius: max(1, side * 1.25 * creep), in: context)
            }
            context.endTransparencyLayer()
            context.restoreGState()
        }
        if melt.amount > 0.01 {
            let center = CGPoint(x: surface.minX + melt.center.x, y: surface.minY + melt.center.y)
            context.setBlendMode(.destinationOut)
            DockWinterGraphics.fillRadial(CGPath(rect: surface, transform: nil),
                                          [(DockWinterGraphics.RGBA.black.opacity(melt.amount), 0),
                                           (DockWinterGraphics.RGBA.black.opacity(melt.amount * 0.6), 0.55),
                                           (DockWinterGraphics.RGBA.black.opacity(0), 1)],
                                          center: center, startRadius: 0, endRadius: DockWinterStyle.meltRadius, in: context)
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }
}
