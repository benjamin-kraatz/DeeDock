import AppKit
import CoreText

/// The new year's text as points for sparks to fly to.
///
/// Draws the text once into a small alpha-only bitmap in the heavy rounded system font, the
/// mockup's 180 pt on a 560 × 210 canvas, and keeps every sixth pixel whose coverage passes 140
/// of 255. Runs once per countdown, so nothing is cached.
nonisolated enum DockFireworksYearGlyphs {
    static let canvas = CGSize(width: 560, height: 210)
    static let fontSize: CGFloat = 180
    /// Pixels between samples, in both directions.
    static let step = 6

    /// The lit sample points of `text`, as offsets in points from the text's centre (y down).
    static func points(for text: String) -> [CGPoint] {
        let width = Int(canvas.width), height = Int(canvas.height)
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return [] }
        let base = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: fontSize) } ?? base
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let lineWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        // The mockup centres the em box at (280, 108) from the top-left. The bitmap context is
        // y up, so the baseline sits half the ascent-minus-descent below that centre, flipped.
        let middleFromTop: CGFloat = 108
        context.textPosition = CGPoint(x: (canvas.width - lineWidth) / 2,
                                       y: canvas.height - middleFromTop - (ascent - descent) / 2)
        CTLineDraw(line, context)
        guard let data = context.data else { return [] }
        let bytes = data.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * height)
        var points: [CGPoint] = []
        // A bitmap context's first row in memory is its top row, so `y` here already runs down.
        for y in stride(from: 0, to: height, by: step) {
            for x in stride(from: 0, to: width, by: step) where bytes[y * context.bytesPerRow + x] > 140 {
                points.append(CGPoint(x: CGFloat(x) - canvas.width / 2, y: CGFloat(y) - canvas.height / 2))
            }
        }
        return points
    }
}
