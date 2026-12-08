import CoreGraphics

/// The snow caps of one dock, kept in a bitmap over the band they can reach.
///
/// Fresh snow lands a few columns at a time, and a melt or a knock changes part of a drift. A full
/// redraw blurs every cap's glow and contact shadow, which cost more than the rest of winter
/// together. ``redraw(_:changedStrips:)`` redraws only the vertical strips around changed columns
/// and leaves the rest of the bitmap as it is.
///
/// A strip must come out exactly as a full redraw would draw it. The caps' blurs carry a change
/// up to ``reach`` points sideways, so the strip that gets replaced is the changed columns widened
/// by that much. The blurs inside it also take in snow up to ``reach`` beyond it, so it is
/// rendered into a scratch bitmap widened once more, and only its middle is copied back.
final class DockWinterCapBitmap {
    /// The band in canvas points, top-left origin, on whole points so strips land on whole pixels.
    let rect: CGRect
    let scale: CGFloat
    /// The latest caps, for the cap layer to draw into ``rect``.
    private(set) var image: CGImage?

    private let context: CGContext
    private var drawnCaps: [Bool] = []

    /// How far one column's change can show sideways: the dark glow's 5-point blur reaches about
    /// 15 points, the contact shadow and strokes less. Rounded up for safety.
    static let reach: CGFloat = 20

    /// A bitmap for caps on `surfaces`, or nil when there is no glass wide enough for one.
    init?(surfaces: [CGRect], cornerRadius: CGFloat, scale: CGFloat) {
        guard let band = Self.band(surfaces: surfaces, cornerRadius: cornerRadius),
              let context = Self.makeContext(band, scale: scale) else { return nil }
        self.rect = band
        self.scale = scale
        self.context = context
    }

    /// Whether the bitmap was made for these surfaces and this corner radius and scale.
    func fits(surfaces: [CGRect], cornerRadius: CGFloat, scale: CGFloat) -> Bool {
        scale == self.scale && Self.band(surfaces: surfaces, cornerRadius: cornerRadius) == rect
    }

    /// Draws every cap anew.
    func redrawAll(_ snow: DockWinterRenderer) {
        context.clear(rect)
        snow.drawCaps(in: context, scale: scale)
        drawnCaps = snow.drawnCaps
        image = context.makeImage()
    }

    /// Redraws the caps in the strips around changed columns, given as canvas x ranges, or all of
    /// them when a cap appeared or vanished or the strips cover most of the band.
    func redraw(_ snow: DockWinterRenderer, changedStrips: [ClosedRange<CGFloat>]) {
        let strips = Self.merged(changedStrips.map { ($0.lowerBound - Self.reach)...($0.upperBound + Self.reach) })
            .compactMap { strip -> CGRect? in
                let r = CGRect(x: strip.lowerBound.rounded(.down), y: rect.minY,
                               width: strip.upperBound.rounded(.up) - strip.lowerBound.rounded(.down), height: rect.height)
                    .intersection(rect)
                return r.isEmpty ? nil : r
            }
        let drawn = snow.drawnCaps
        guard image != nil, drawn == drawnCaps,
              strips.reduce(0, { $0 + $1.width + Self.reach * 2 }) < rect.width * 0.6 else {
            redrawAll(snow)
            return
        }
        for strip in strips {
            let scratchRect = strip.insetBy(dx: -Self.reach, dy: 0).intersection(rect)
            // A strip that cannot be drawn would leave stale snow beside the new strips.
            guard let scratch = Self.makeContext(scratchRect, scale: scale) else { return redrawAll(snow) }
            snow.drawCaps(in: scratch, scale: scale)
            guard let image = scratch.makeImage() else { return redrawAll(snow) }
            context.saveGState()
            context.clip(to: strip)
            context.setBlendMode(.copy)
            // Both bitmaps sit on whole pixels at the same scale, so the copy is 1:1.
            context.interpolationQuality = .none
            DockWinterGraphics.drawImage(image, in: scratchRect, context: context)
            context.restoreGState()
        }
        image = context.makeImage()
    }

    /// The canvas x ranges whose drift columns differ between two frames, or nil when the drifts
    /// cannot be compared column by column.
    ///
    /// Each range covers its columns plus one point either side, since the contour joins 1-point
    /// samples with straight lines.
    static func changedStrips(from old: [DockWinterDrift], to new: [DockWinterDrift],
                              surfaces: [CGRect]) -> [ClosedRange<CGFloat>]? {
        guard old.count == new.count else { return nil }
        var strips: [ClosedRange<CGFloat>] = []
        for (index, surface) in surfaces.enumerated() where index < new.count && surface.width > 1 {
            let before = old[index].fill, after = new[index].fill
            guard before.count == after.count else { return nil }
            let column = surface.width / CGFloat(after.count)
            // One range per run of changed columns; ``redraw(_:changedStrips:)`` joins runs whose
            // widened strips overlap.
            var bin = 0
            while bin < after.count {
                guard before[bin] != after[bin] else { bin += 1; continue }
                let first = bin
                while bin < after.count, before[bin] != after[bin] { bin += 1 }
                strips.append((surface.minX + CGFloat(first) * column - 1)...(surface.minX + CGFloat(bin) * column + 1))
            }
        }
        return strips
    }

    // MARK: Helpers

    /// The band the caps can reach, on whole points: the tallest drift and the glow's reach above
    /// it, and the corner curve, overhang, and contact shadow below the glass's top edge.
    private static func band(surfaces: [CGRect], cornerRadius: CGFloat) -> CGRect? {
        let margin: CGFloat = 16
        let rise = DockWinterStyle.capDepth * DockWinterDrift.maxFill + margin
        let drop = cornerRadius + DockWinterStyle.overhang + 6 + margin
        let band = surfaces.filter { $0.width > 1 }
            .map { CGRect(x: $0.minX - margin, y: $0.minY - rise, width: $0.width + margin * 2, height: rise + min($0.height, drop)) }
            .reduce(CGRect.null) { $0.union($1) }
        return band.isNull ? nil : band.integral
    }

    /// A bitmap over `rect` whose user space is top-left canvas points, and whose base space is
    /// y-up pixels, which the caps' CoreGraphics shadows need.
    private static func makeContext(_ rect: CGRect, scale: CGFloat) -> CGContext? {
        guard let context = CGContext(data: nil, width: Int((rect.width * scale).rounded()), height: Int((rect.height * scale).rounded()),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: DockWinterGraphics.colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.translateBy(x: 0, y: rect.height * scale)
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        return context
    }

    /// Sorted ranges with overlapping ones joined.
    private static func merged(_ ranges: [ClosedRange<CGFloat>]) -> [ClosedRange<CGFloat>] {
        ranges.sorted { $0.lowerBound < $1.lowerBound }.reduce(into: []) { result, range in
            if let last = result.last, range.lowerBound <= last.upperBound {
                result[result.count - 1] = last.lowerBound...max(last.upperBound, range.upperBound)
            } else {
                result.append(range)
            }
        }
    }
}
