import CoreGraphics
import SwiftUI

/// The SwiftUI `GraphicsContext` calls the holiday parts were tuned with, on a CoreGraphics bitmap.
///
/// The parts keep building their shapes as SwiftUI `Path`s; only the drawing goes through here.
/// User space is the dock canvas in points, origin top-left, y down. The bitmap's base space is
/// y-up pixels at ``scale`` pixels per point, which shadows need: CoreGraphics applies shadow
/// offset and blur in base space. See ``DockWinterGraphics`` for the color and gradient rules.
///
/// Like a `GraphicsContext` copy, ``with(_:)`` scopes transforms, clips, blend modes, and shadows
/// to a closure. Blend modes act within the canvas only, as they do in a SwiftUI `Canvas`.
nonisolated struct DockHolidayCanvas {
    typealias RGBA = DockWinterGraphics.RGBA
    typealias Stop = DockWinterGraphics.Stop

    let context: CGContext
    /// Pixels per point in the bitmap's base space.
    let scale: CGFloat
    /// Gradients, glow masks, and part images kept across frames by the canvas's owner.
    let cache: DockHolidayCanvasCache

    /// Runs `body` with the current state saved, and restores it after, like drawing through a
    /// copy of a `GraphicsContext`.
    func with(_ body: () -> Void) {
        context.saveGState()
        body()
        context.restoreGState()
    }

    /// Runs `body` into a transparency layer, like `GraphicsContext.drawLayer(content:)`: a
    /// shadow or blend mode set before applies to the layer as a whole.
    ///
    /// A layer spans the clip, and CoreGraphics blurs a shadowed layer's whole area, so `bounds`
    /// limits it to what `body` draws. It must also hold the shadow, ``shadowReach(radius:y:)``
    /// beyond the drawing; nothing outside it shows.
    func layer(in bounds: CGRect, _ body: () -> Void) {
        context.saveGState()
        context.clip(to: bounds)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        body()
        context.endTransparencyLayer()
        context.restoreGState()
    }

    /// How far a ``shadow(_:radius:x:y:)`` of this radius and offset reaches beyond the shape
    /// casting it, in points: three standard deviations of the blur, plus the offset.
    static func shadowReach(radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> CGFloat {
        3 * radius + max(abs(x), abs(y)) + 1
    }

    func translate(_ x: CGFloat, _ y: CGFloat) { context.translateBy(x: x, y: y) }
    func rotate(_ radians: CGFloat) { context.rotate(by: radians) }
    func scale(_ x: CGFloat, _ y: CGFloat) { context.scaleBy(x: x, y: y) }
    func blend(_ mode: CGBlendMode) { context.setBlendMode(mode) }

    func clip(to path: Path) {
        context.addPath(path.cgPath)
        context.clip()
    }

    /// A drop shadow on what is drawn next, matching `GraphicsContext.Filter.shadow(color:radius:x:y:)`.
    ///
    /// CoreGraphics applies offset and blur in base space, ignoring the current transform, so
    /// they are screen points here. The parts that cast shadows were compared against SwiftUI.
    func shadow(_ color: RGBA, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) {
        // Base space is y-up, so a shadow `y` points down on screen goes in as -y.
        context.setShadow(offset: CGSize(width: x * scale, height: -y * scale),
                          blur: DockWinterGraphics.shadowBlur(radius, scale: scale), color: color.cgColor)
    }

    // MARK: Fills and strokes

    func fill(_ path: Path, _ color: RGBA) {
        DockWinterGraphics.fill(path.cgPath, color, in: context)
    }

    /// Fills `path` with a linear gradient that keeps its end colors beyond the end points, as SwiftUI does.
    func fill(_ path: Path, linear stops: [Stop], from start: CGPoint, to end: CGPoint) {
        context.saveGState()
        context.addPath(path.cgPath)
        context.clip()
        context.drawLinearGradient(cache.gradient(stops), start: start, end: end,
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    /// Fills `path` with a radial gradient around `center`, padded on both sides like SwiftUI's.
    func fill(_ path: Path, radial stops: [Stop], center: CGPoint, startRadius: CGFloat = 0, endRadius: CGFloat) {
        context.saveGState()
        context.addPath(path.cgPath)
        context.clip()
        context.drawRadialGradient(cache.gradient(stops), startCenter: center, startRadius: startRadius, endCenter: center,
                                   endRadius: endRadius, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    /// Strokes with SwiftUI's `StrokeStyle` defaults unless given: butt caps, miter joins.
    func stroke(_ path: Path, _ color: RGBA, lineWidth: CGFloat, cap: CGLineCap = .butt, join: CGLineJoin = .miter) {
        context.saveGState()
        context.addPath(path.cgPath)
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(lineWidth)
        context.setLineCap(cap)
        context.setLineJoin(join)
        context.strokePath()
        context.restoreGState()
    }

    /// Fills the disc of `radius` around `center` with a radial gradient whose last stop is
    /// transparent, like `fill(_:radial:center:endRadius:)` on a square around the disc, at `alpha`.
    ///
    /// When every visible stop has the same color, the gradient is that color under an alpha
    /// profile, because SwiftUI blends stops premultiplied. The profile then comes from a cached
    /// mask rendered at the disc's size in pixels and placed on whole pixels, and the disc is one
    /// color fill through it: far cheaper than shading or resampling every pixel. The disc moves
    /// by under half a pixel and its diameter rounds to whole pixels, which these soft glows
    /// hide. Other gradients are filled directly.
    /// - Parameter clip: Where the fill this replaces stopped, if it ended inside the disc.
    func glow(_ stops: [Stop], center: CGPoint, radius: CGFloat, alpha: CGFloat = 1, clip: CGRect? = nil) {
        guard radius > 0, alpha > 0 else { return }
        let visible = stops.filter { $0.color.alpha > 0 }
        guard let color = visible.first?.color,
              visible.allSatisfy({ $0.color.red == color.red && $0.color.green == color.green && $0.color.blue == color.blue })
        else {
            with {
                if let clip { context.clip(to: clip) }
                context.setAlpha(alpha)
                fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                     radial: stops, center: center, endRadius: radius)
            }
            return
        }
        // Work in base space (y-up pixels) so the mask lands on whole pixels whatever the transform.
        let ctm = context.ctm
        let pixelCenter = center.applying(ctm)
        let pixelRadius = radius * sqrt(abs(ctm.a * ctm.d - ctm.b * ctm.c))
        let diameter = max(1, Int((pixelRadius * 2).rounded()))
        let size = CGFloat(diameter)
        guard let mask = cache.glowMask(stops.map { (alpha: $0.color.alpha, location: $0.location) }, diameter: diameter)
        else { return }
        context.saveGState()
        if let clip { context.clip(to: clip) }
        context.concatenate(ctm.inverted())
        let rect = CGRect(x: (pixelCenter.x - size / 2).rounded(), y: (pixelCenter.y - size / 2).rounded(), width: size, height: size)
        context.clip(to: rect, mask: mask)
        context.setFillColor(RGBA(color.red, color.green, color.blue, alpha).cgColor)
        context.fill(rect)
        context.restoreGState()
    }

    /// Draws a part that changes rarely from the image it last drew for `key`, drawing it anew
    /// into an image only when `key`, `bounds`, or the scale changed.
    ///
    /// The image covers `bounds` rounded out to whole points, so its pixels line up with the
    /// canvas's and it is drawn 1:1. That draws the same pixels as `body` would directly when the
    /// part goes first onto an empty canvas, or is drawn wholly in normal blending. `key` must
    /// capture everything `body` reads, and `body` must stay inside `bounds`, shadows included.
    func cached(_ key: AnyHashable, in bounds: CGRect, _ body: (DockHolidayCanvas) -> Void) {
        let bounds = bounds.integral
        guard !bounds.isEmpty else { return }
        var image = cache.part(key, bounds: bounds, scale: scale)
        if image == nil {
            let width = Int((bounds.width * scale).rounded()), height = Int((bounds.height * scale).rounded())
            guard let part = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                       space: DockWinterGraphics.colorSpace,
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            // The same top-left point space as the canvas, moved so `bounds` fills the bitmap.
            part.translateBy(x: 0, y: CGFloat(height))
            part.scaleBy(x: scale, y: -scale)
            part.translateBy(x: -bounds.minX, y: -bounds.minY)
            body(DockHolidayCanvas(context: part, scale: scale, cache: cache))
            image = part.makeImage()
            if let image { cache.store(image, for: key, bounds: bounds, scale: scale) }
        }
        guard let image else { return }
        context.saveGState()
        context.interpolationQuality = .none
        DockWinterGraphics.drawImage(image, in: bounds, context: context)
        context.restoreGState()
    }

    /// Two evenly spaced stops, like `Gradient(colors:)` with two colors.
    static func stops(_ first: RGBA, _ second: RGBA) -> [Stop] {
        [(first, 0), (second, 1)]
    }
}

/// What a ``DockHolidayCanvas`` keeps across frames: gradients, glow masks, and the images of
/// parts that rarely change. Not thread-safe: one owner draws all its frames on one thread.
///
/// Building a gradient resamples it to match SwiftUI's premultiplied blending (see
/// ``DockWinterGraphics/gradient(_:)``), which cost more than filling a small shape with it.
/// Gradients and glow masks are matched after rounding each component to 1/1024, finer than an 8-bit
/// pixel shows, so flickering brightness still reuses them.
nonisolated final class DockHolidayCanvasCache {
    private var gradients: [[Int32]: CGGradient] = [:]
    private var glowMasks: [[Int32]: CGImage] = [:]
    private static let gray = CGColorSpaceCreateDeviceGray()
    private var parts: [AnyHashable: (bounds: CGRect, scale: CGFloat, image: CGImage)] = [:]

    func gradient(_ stops: [DockWinterGraphics.Stop]) -> CGGradient {
        let key = Self.key(stops)
        if let gradient = gradients[key] { return gradient }
        // Brightness takes many values over a minute; start over rather than grow without bound.
        if gradients.count >= 2048 { gradients.removeAll(keepingCapacity: true) }
        let gradient = DockWinterGraphics.gradient(stops)
        gradients[key] = gradient
        return gradient
    }

    /// A grey disc `diameter` pixels across whose value runs through `profile`'s alphas from
    /// the centre out to the edge, for clipping a glow's single color.
    func glowMask(_ profile: [(alpha: CGFloat, location: CGFloat)], diameter: Int) -> CGImage? {
        var key = profile.flatMap { [Int32(($0.alpha * 1024).rounded()), Int32(($0.location * 1024).rounded())] }
        key.append(Int32(diameter))
        if let mask = glowMasks[key] { return mask }
        // A few profiles at diameters up to a few hundred pixels; start over rather than grow.
        if glowMasks.count >= 256 { glowMasks.removeAll(keepingCapacity: true) }
        guard let context = CGContext(data: nil, width: diameter, height: diameter, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: Self.gray, bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let gradient = CGGradient(colorSpace: Self.gray, colorComponents: profile.flatMap { [$0.alpha, 1] },
                                        locations: profile.map(\.location), count: profile.count)
        else { return nil }
        // Grey values interpolate linearly, as a single color's alpha does under premultiplied blending.
        let center = CGPoint(x: CGFloat(diameter) / 2, y: CGFloat(diameter) / 2)
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center,
                                   endRadius: CGFloat(diameter) / 2, options: [.drawsBeforeStartLocation])
        let mask = context.makeImage()
        glowMasks[key] = mask
        return mask
    }

    /// The image of a part last drawn for `key` over `bounds` at `scale`, if any.
    func part(_ key: AnyHashable, bounds: CGRect, scale: CGFloat) -> CGImage? {
        guard let part = parts[key], part.bounds == bounds, part.scale == scale else { return nil }
        return part.image
    }

    func store(_ image: CGImage, for key: AnyHashable, bounds: CGRect, scale: CGFloat) {
        // A part's key changes as the dock moves; only the latest few are worth keeping.
        if parts.count >= 8 { parts.removeAll(keepingCapacity: true) }
        parts[key] = (bounds, scale, image)
    }

    private static func key(_ stops: [DockWinterGraphics.Stop]) -> [Int32] {
        var key: [Int32] = []
        key.reserveCapacity(stops.count * 5)
        for stop in stops {
            for value in [stop.color.red, stop.color.green, stop.color.blue, stop.color.alpha, stop.location] {
                key.append(Int32((value * 1024).rounded()))
            }
        }
        return key
    }
}
