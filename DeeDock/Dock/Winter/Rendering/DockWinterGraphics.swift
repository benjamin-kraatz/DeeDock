import CoreGraphics

/// CoreGraphics stand-ins for the SwiftUI `GraphicsContext` calls DOKK Winter was tuned with.
///
/// Every winter renderer draws into a context whose user space is the dock canvas in points,
/// origin top-left, y down. Colors are sRGB, like `Color(red:green:blue:)`. Two SwiftUI behaviors
/// need care to keep the approved look:
/// - SwiftUI interpolates gradients with premultiplied alpha, CoreGraphics without. ``gradient(_:)``
///   resamples stops whose alphas differ, so a fade toward a transparent stop does not darken.
/// - A SwiftUI blur or shadow of radius `r` matches a CoreGraphics shadow blur of `2r`.
///   CoreGraphics applies shadow offset and blur in the context's base space, not its user space,
///   so ``shadowBlur(_:scale:)`` and callers that set shadows need the base space's pixels per point.
nonisolated enum DockWinterGraphics {
    static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    /// An sRGB color with straight alpha, the shape SwiftUI's `Color(red:green:blue:).opacity(_:)` has.
    struct RGBA: Equatable {
        var red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat

        init(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }

        static let white = RGBA(1, 1, 1)
        static let black = RGBA(0, 0, 0)

        /// Multiplies alpha, like `Color.opacity(_:)`.
        func opacity(_ value: CGFloat) -> RGBA { RGBA(red, green, blue, alpha * value) }

        var cgColor: CGColor { CGColor(colorSpace: DockWinterGraphics.colorSpace, components: [red, green, blue, alpha])! }
    }

    /// One gradient stop; `location` runs 0 to 1.
    typealias Stop = (color: RGBA, location: CGFloat)

    /// A CoreGraphics gradient that renders like the SwiftUI `Gradient` with these stops.
    ///
    /// SwiftUI blends neighbouring stops in premultiplied space. Between two stops of different
    /// alpha, this adds samples of that blend, so CoreGraphics' straight interpolation between
    /// close samples lands within a step of it.
    static func gradient(_ stops: [Stop]) -> CGGradient {
        var colors: [CGColor] = []
        var locations: [CGFloat] = []
        for (index, stop) in stops.enumerated() {
            guard index > 0 else {
                colors.append(stop.color.cgColor)
                locations.append(stop.location)
                continue
            }
            let previous = stops[index - 1]
            let samples = previous.color.alpha == stop.color.alpha ? 1 : 12
            for step in 1...samples {
                let t = CGFloat(step) / CGFloat(samples)
                colors.append(premultipliedMix(previous.color, stop.color, t).cgColor)
                locations.append(previous.location + (stop.location - previous.location) * t)
            }
        }
        return CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: locations)!
    }

    private static func premultipliedMix(_ a: RGBA, _ b: RGBA, _ t: CGFloat) -> RGBA {
        let alpha = a.alpha + (b.alpha - a.alpha) * t
        guard alpha > 0 else { return RGBA(b.red, b.green, b.blue, 0) }
        func channel(_ x: CGFloat, _ y: CGFloat) -> CGFloat { (x * a.alpha + (y * b.alpha - x * a.alpha) * t) / alpha }
        return RGBA(channel(a.red, b.red), channel(a.green, b.green), channel(a.blue, b.blue), alpha)
    }

    /// The CoreGraphics shadow blur, in base-space pixels, for a SwiftUI blur or shadow `radius` in points.
    static func shadowBlur(_ radius: CGFloat, scale: CGFloat) -> CGFloat { radius * 2 * scale }

    // MARK: Drawing

    static func fill(_ path: CGPath, _ color: RGBA, in context: CGContext) {
        context.addPath(path)
        context.setFillColor(color.cgColor)
        context.fillPath()
    }

    static func fillRect(_ rect: CGRect, _ color: RGBA, in context: CGContext) {
        context.setFillColor(color.cgColor)
        context.fill(rect)
    }

    static func fillEllipse(in rect: CGRect, _ color: RGBA, in context: CGContext) {
        context.setFillColor(color.cgColor)
        context.fillEllipse(in: rect)
    }

    static func stroke(_ path: CGPath, _ color: RGBA, lineWidth: CGFloat, lineCap: CGLineCap = .butt, in context: CGContext) {
        context.addPath(path)
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(lineWidth)
        context.setLineCap(lineCap)
        context.strokePath()
        context.setLineCap(.butt)
    }

    /// Fills `path` with a linear gradient that keeps its end colors beyond the end points, as SwiftUI does.
    static func fillLinear(_ path: CGPath, _ stops: [Stop], from start: CGPoint, to end: CGPoint, in context: CGContext) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.drawLinearGradient(gradient(stops), start: start, end: end,
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    /// Fills `path` with a radial gradient around `center`, padded on both sides like SwiftUI's.
    static func fillRadial(_ path: CGPath, _ stops: [Stop], center: CGPoint, startRadius: CGFloat, endRadius: CGFloat,
                           in context: CGContext) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.drawRadialGradient(gradient(stops), startCenter: center, startRadius: startRadius, endCenter: center,
                                   endRadius: endRadius, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    /// Draws `image` with its top-left corner at `rect`'s, upright in the top-left canvas space.
    static func drawImage(_ image: CGImage, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }

    /// A polyline path, like SwiftUI's `Path.addLines(_:)`: a new subpath through the points.
    static func addLines(_ points: [CGPoint], to path: CGMutablePath) {
        guard !points.isEmpty else { return }
        path.addLines(between: points)
    }
}
