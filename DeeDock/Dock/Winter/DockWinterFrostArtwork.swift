import CoreGraphics
import Foundation

/// The frost that grows into a surface's corners: a cool haze, fine rime, and fern-like
/// dendrites that branch at 60 degrees, as ice crystals do.
///
/// Each corner is one bitmap drawn once and cached by size, seed, and appearance, never on a
/// pointer move or animation frame. The corner sits at the bitmap's top-left; the overlay mirrors
/// it into the surface's other corners.
@MainActor
enum DockWinterFrostArtwork {
    /// Which corner of a surface, in screen terms.
    enum Corner: CaseIterable {
        case bottomLeading, topTrailing, bottomTrailing, topLeading

        /// Share of the full reach; the mockup's frost is heaviest bottom-left and top-right.
        var weight: CGFloat {
            switch self {
            case .bottomLeading: 1
            case .topTrailing: 0.8
            case .bottomTrailing: 0.4
            case .topLeading: 0.3
            }
        }
    }

    /// How far one corner's frost reaches into a surface of `restingWidth`. Uses the resting width
    /// so magnification does not regrow the frost.
    static func reach(_ corner: Corner, restingWidth: CGFloat) -> CGFloat {
        min(DockWinterStyle.frostMaxReach, (34 + restingWidth * 0.16) * corner.weight)
            * min(1.4, DockWinterStyle.frostAmount / 0.7)
    }

    private struct Key: Hashable {
        let reach: Int
        let seed: UInt64
        let dark: Bool
        let scale: Int
    }

    private static var cache: [Key: CGImage] = [:]

    /// The corner bitmap at `scale` pixels per point, or nil when the reach is too small to draw.
    static func image(reach: CGFloat, seed: UInt64, dark: Bool, scale: CGFloat) -> CGImage? {
        // Two-point buckets: a resized dock reuses nearby bitmaps instead of growing the cache.
        let bucket = Int((reach / 2).rounded()) * 2
        guard bucket >= 6 else { return nil }
        let key = Key(reach: bucket, seed: seed, dark: dark, scale: Int(scale.rounded()))
        if let cached = cache[key] { return cached }
        guard let image = render(reach: CGFloat(bucket), seed: seed, dark: dark, scale: CGFloat(key.scale)) else { return nil }
        if cache.count > 64 { cache.removeAll() }
        cache[key] = image
        return image
    }

    private static func render(reach: CGFloat, seed: UInt64, dark: Bool, scale: CGFloat) -> CGImage? {
        let pixels = Int(ceil(reach * scale))
        guard pixels > 0, let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Top-left origin in points, matching the overlay's canvas.
        context.translateBy(x: 0, y: CGFloat(pixels))
        context.scaleBy(x: scale, y: -scale)
        var random = DockWinterRandom(seed: seed)
        let amount = DockWinterStyle.frostAmount
        let space = CGColorSpace(name: CGColorSpace.sRGB)!

        // Haze, densest in the corner.
        let haze = [CGColor(srgbRed: 0.92, green: 0.95, blue: 1, alpha: 0.28 * amount),
                    CGColor(srgbRed: 0.92, green: 0.95, blue: 1, alpha: 0.08 * amount),
                    CGColor(srgbRed: 0.92, green: 0.95, blue: 1, alpha: 0)] as CFArray
        if let gradient = CGGradient(colorsSpace: space, colors: haze, locations: [0, 0.5, 1]) {
            context.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: reach, options: [])
        }

        // Rime: fine speckle that thins with distance. On light glass a cool shadow keeps it legible.
        let count = Int(reach * reach / 7)
        for _ in 0..<count {
            let distance = reach * pow(random.unit(), 1.8), angle = random.unit() * .pi / 2
            let x = cos(angle) * distance, y = sin(angle) * distance
            let alpha = (1 - distance / reach) * (0.25 + random.unit() * 0.6)
            let size = 0.3 + random.unit() * 0.8
            if !dark {
                context.setFillColor(CGColor(srgbRed: 0.31, green: 0.43, blue: 0.59, alpha: alpha * 0.35))
                context.fill(CGRect(x: x + 0.4, y: y + 0.4, width: size, height: size))
            }
            context.setFillColor(CGColor(gray: 1, alpha: alpha))
            context.fill(CGRect(x: x, y: y, width: size, height: size))
        }

        // Dendrites growing in from both edges and the corner itself.
        context.setLineCap(.round)
        func segment(_ a: CGPoint, _ b: CGPoint, width: CGFloat, alpha: CGFloat) {
            if !dark {
                context.setStrokeColor(CGColor(srgbRed: 0.27, green: 0.39, blue: 0.55, alpha: alpha * 0.45))
                context.setLineWidth(width)
                context.strokeLineSegments(between: [CGPoint(x: a.x + 0.5, y: a.y + 0.5), CGPoint(x: b.x + 0.5, y: b.y + 0.5)])
            }
            context.setStrokeColor(CGColor(gray: 1, alpha: alpha))
            context.setLineWidth(width)
            context.strokeLineSegments(between: [a, b])
        }
        func grow(_ start: CGPoint, _ angle: CGFloat, _ length: CGFloat, _ depth: Int) {
            var point = start, angle = angle, walked: CGFloat = 0
            var side: CGFloat = random.unit() < 0.5 ? 1 : -1
            while walked < length {
                let step = 1.6 + random.unit() * 1.2
                angle += (random.unit() - 0.5) * 0.16
                let next = CGPoint(x: point.x + cos(angle) * step, y: point.y + sin(angle) * step)
                let distance = hypot(next.x, next.y)
                guard distance <= reach else { return }
                let alpha = min(0.75, 0.55 * amount) * (1 - distance / reach) + 0.04
                segment(point, next, width: depth == 2 ? 0.7 : (depth == 1 ? 0.5 : 0.35), alpha: alpha)
                point = next
                walked += step
                if depth > 0, random.unit() < 0.38 {
                    grow(point, angle + side * (.pi / 3) * (0.85 + random.unit() * 0.3),
                         (length - walked) * (0.3 + random.unit() * 0.3), depth - 1)
                    side = -side
                }
            }
        }
        var offset: CGFloat = 3
        while offset < reach * 0.75 {
            grow(CGPoint(x: offset, y: 0), .pi / 2 + (random.unit() - 0.5) * 0.9 - 0.25, (reach - offset) * (0.35 + random.unit() * 0.55), 2)
            grow(CGPoint(x: 0, y: offset), (random.unit() - 0.5) * 0.9 + 0.25, (reach - offset) * (0.35 + random.unit() * 0.55), 2)
            offset += 6 + random.unit() * 9
        }
        grow(.zero, .pi / 4 + (random.unit() - 0.5) * 0.3, reach * 0.9, 2)
        return context.makeImage()
    }
}
