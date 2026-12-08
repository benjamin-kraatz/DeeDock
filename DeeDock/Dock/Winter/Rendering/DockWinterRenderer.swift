import CoreGraphics

/// Draws a ``DockWinterField``'s snow into the dock canvas with CoreGraphics: the cap on each
/// surface's top edge, glints, falling flakes, and puffs. Stateless; everything comes in.
///
/// The parts are split by how often they change, because ``DockWinterLayerView`` gives each its
/// own layer: the caps redraw only when a drift, the glass, or the wetness changes, while glints,
/// flakes, and puffs move every frame. Composited bottom to top, the layers draw what the single
/// SwiftUI canvas did in one pass: water on the glass, caps, glints, water off the glass, flakes.
/// Frost and water are drawn by ``DockWinterFrostRenderer`` and ``DockWinterWaterRenderer``.
nonisolated struct DockWinterRenderer {
    typealias RGBA = DockWinterGraphics.RGBA

    let field: DockWinterField
    let surfaces: [CGRect]
    let cornerRadius: CGFloat
    let dark: Bool
    let animates: Bool

    /// The caps, without glints, into a context with top-left canvas user space.
    ///
    /// The caps' contact shadow and glow are CoreGraphics shadows, set in the context's base space.
    /// The context must be a bitmap context whose base space is y-up pixels at `scale` pixels per
    /// point, as ``DockWinterLayerView`` makes for them.
    func drawCaps(in context: CGContext, scale: CGFloat) {
        for (index, surface) in surfaces.enumerated() where surface.width > 1 && index < field.drifts.count {
            drawCap(field.drifts[index], surface: surface, radius: radius(of: surface), scale: scale, in: context)
        }
    }

    /// Brief sparkles at fixed spots in each drift. Empty under Reduce Motion.
    func drawGlints(in context: CGContext) {
        guard animates else { return }
        for (index, surface) in surfaces.enumerated() where surface.width > 1 && index < field.drifts.count {
            drawGlints(field.drifts[index], surface: surface, index: index, radius: radius(of: surface), in: context)
        }
    }

    /// Per surface, whether ``drawCaps(in:scale:)`` draws a cap there. A drift with no snow higher
    /// than 0.2 points draws nothing at all, so a change in a few columns can clear or bring back
    /// a whole cap.
    var drawnCaps: [Bool] {
        surfaces.indices.map { index in
            let surface = surfaces[index]
            guard surface.width > 1, index < field.drifts.count else { return false }
            let radius = radius(of: surface)
            // The same 1-point samples as the cap's contour.
            return stride(from: 0, through: surface.width, by: 1).contains {
                field.drifts[index].height($0, width: surface.width, radius: radius) > 0.2
            }
        }
    }

    private func radius(of surface: CGRect) -> CGFloat {
        min(cornerRadius, min(surface.width, surface.height) / 2)
    }

    /// A snow color, shifted toward wet, grayer blue as the snow warms.
    private func snow(_ dry: (CGFloat, CGFloat, CGFloat), wet: (CGFloat, CGFloat, CGFloat)) -> RGBA {
        let t = field.wetness
        return RGBA(dry.0 + (wet.0 - dry.0) * t, dry.1 + (wet.1 - dry.1) * t, dry.2 + (wet.2 - dry.2) * t)
    }

    // MARK: Snow cap

    private func drawCap(_ drift: DockWinterDrift, surface: CGRect, radius: CGFloat, scale: CGFloat, in context: CGContext) {
        let width = surface.width
        // The whole drift decides whether there is a cap at all, as in ``drawnCaps``.
        guard stride(from: 0, through: width, by: 1).contains(where: { drift.height($0, width: width, radius: radius) > 0.2 })
        else { return }
        // Only the columns inside the context's clip, plus a margin, so redrawing a strip of the
        // cap bitmap does not trace and blur the whole cap: the contact shadow's shape is drawn
        // off-canvas, outside any clip, and CoreGraphics blurs all of it. The cut ends lie outside
        // the clip, so what lands inside it is unchanged; a full-band bitmap keeps every column.
        let visible = context.boundingBoxOfClipPath
        var x = max(0, (visible.minX - surface.minX - 4).rounded(.down))
        let end = min(width, visible.maxX - surface.minX + 4)
        guard x <= end else { return }
        var top: [CGPoint] = [], bottom: [CGPoint] = []
        while x <= end {
            let edge = DockWinterDrift.edgeY(x, width: width, radius: radius)
            let height = drift.height(x, width: width, radius: radius)
            top.append(CGPoint(x: surface.minX + x, y: surface.minY + edge - height))
            bottom.append(CGPoint(x: surface.minX + x, y: surface.minY + edge + drift.overhang(x, width: width, radius: radius)))
            x += 1
        }
        // Two subpaths, as the tuned SwiftUI path had: the top contour and the reversed bottom
        // contour, each closed by its chord. Under the nonzero rule their windings cancel below
        // the bottom contour, which leaves the drift between the two contours.
        // That needs the contours to meet at the drift's ends. A cut drift, or one that still has
        // snow at an end, as on square corners, joins its ends instead: one subpath along the top
        // and back along the bottom. Two chords there would leave the band between them unfilled.
        let endsOnGlass = drift.height(0, width: width, radius: radius) <= 0
            && drift.height(width, width: width, radius: radius) <= 0
        let body = CGMutablePath()
        if top.count == Int(width) + 1, endsOnGlass {
            DockWinterGraphics.addLines(top, to: body)
            DockWinterGraphics.addLines(bottom.reversed(), to: body)
        } else {
            DockWinterGraphics.addLines(top + bottom.reversed(), to: body)
        }
        body.closeSubpath()

        // Contact shadow on the glass: the body blurred by 1.6 points and moved down as much. Only
        // the shadow lands on the canvas; the shape itself is drawn far off to the right.
        let away: CGFloat = 100_000
        context.saveGState()
        context.setShadow(offset: CGSize(width: -away * scale, height: -1.6 * scale),
                          blur: DockWinterGraphics.shadowBlur(1.6, scale: scale),
                          color: (dark ? RGBA(0, 0.03, 0.1).opacity(0.5) : RGBA(0.2, 0.29, 0.45).opacity(0.42)).cgColor)
        context.translateBy(x: away, y: 0)
        DockWinterGraphics.fill(body, .black, in: context)
        context.restoreGState()

        // The drift, with a soft cold glow on dark glass. Warm snow turns grayer and slightly
        // see-through, and its glow fades.
        let wet = field.wetness
        let stops: [DockWinterGraphics.Stop] = [
            (snow((1, 1, 1), wet: (0.82, 0.88, 0.95)), 0),
            (dark ? snow((0.945, 0.965, 1), wet: (0.74, 0.82, 0.92)) : snow((0.933, 0.953, 0.984), wet: (0.72, 0.8, 0.9)), 0.6),
            (dark ? snow((0.79, 0.85, 0.95), wet: (0.6, 0.7, 0.85)) : snow((0.765, 0.827, 0.918), wet: (0.56, 0.66, 0.8)), 1),
        ]
        context.saveGState()
        context.setAlpha(1 - 0.12 * wet)
        if dark {
            context.setShadow(offset: .zero, blur: DockWinterGraphics.shadowBlur(5, scale: scale),
                              color: RGBA(0.86, 0.92, 1).opacity(0.55 * (1 - 0.6 * wet)).cgColor)
        }
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        DockWinterGraphics.fillLinear(body, stops, from: CGPoint(x: 0, y: surface.minY - DockWinterStyle.capDepth - 2),
                                      to: CGPoint(x: 0, y: surface.minY + 4), in: context)
        context.endTransparencyLayer()
        context.restoreGState()

        if wet > 0.05 {
            // Wet snow catches a glossy line along its crest.
            let crest = CGMutablePath()
            DockWinterGraphics.addLines(top.map { CGPoint(x: $0.x, y: $0.y + 0.8) }, to: crest)
            DockWinterGraphics.stroke(crest, RGBA.white.opacity(0.5 * wet), lineWidth: 0.8, in: context)
        }
        // A cool underside so the cap reads as volume rather than a white line.
        context.saveGState()
        context.addPath(body)
        context.clip()
        let line = CGMutablePath()
        DockWinterGraphics.addLines(bottom.map { CGPoint(x: $0.x, y: $0.y - 0.5) }, to: line)
        DockWinterGraphics.stroke(line, dark ? RGBA(0.55, 0.67, 0.86).opacity(0.7) : RGBA(0.47, 0.59, 0.75).opacity(0.55),
                                  lineWidth: 1, in: context)
        context.restoreGState()
        if !dark {
            let outline = CGMutablePath()
            DockWinterGraphics.addLines(top, to: outline)
            DockWinterGraphics.stroke(outline, RGBA(0.37, 0.47, 0.63).opacity(0.45), lineWidth: 0.6, in: context)
        }
    }

    private func drawGlints(_ drift: DockWinterDrift, surface: CGRect, index: Int, radius: CGFloat, in context: CGContext) {
        let width = surface.width
        var random = DockWinterRandom(seed: 0x611_7700 &+ UInt64(index))
        let time = CGFloat(field.time)
        for _ in 0..<Int(width / 9) {
            let u = random.unit(), v = 0.25 + random.unit() * 0.5, phase = random.unit() * 6.28, speed = 0.6 + random.unit() * 1.6
            let x = u * width
            let height = drift.height(x, width: width, radius: radius)
            guard height >= 2 else { continue }
            // Wet snow stops sparkling.
            let alpha = pow(max(0, sin(time * speed + phase)), 14) * (1 - field.wetness)
            guard alpha >= 0.05 else { continue }
            let point = CGPoint(x: surface.minX + x, y: surface.minY + DockWinterDrift.edgeY(x, width: width, radius: radius) - height * v)
            DockWinterGraphics.fillRect(CGRect(x: point.x - 0.5, y: point.y - 0.5, width: 1, height: 1), RGBA.white.opacity(alpha), in: context)
            DockWinterGraphics.fillRect(CGRect(x: point.x - 2, y: point.y - 0.25, width: 4, height: 0.5),
                                        RGBA.white.opacity(alpha * 0.35), in: context)
            DockWinterGraphics.fillRect(CGRect(x: point.x - 0.25, y: point.y - 2, width: 0.5, height: 4),
                                        RGBA.white.opacity(alpha * 0.35), in: context)
        }
    }

    // MARK: Snowfall and puffs

    /// Falling flakes and knocked-off puffs.
    func drawFlakes(in context: CGContext) {
        let shade = RGBA(0.35, 0.45, 0.59)
        // Over warm snow, flakes thin out as if melting on the way down.
        let warmth = max(0.3, 1 - field.meltRate * 0.35)
        for flake in field.flakes {
            let alpha = DockWinterField.fadeIn(flake) * warmth
            guard alpha > 0.01 else { continue }
            dot(CGPoint(x: field.swayedX(flake), y: flake.y), radius: flake.radius, alpha: alpha, shade: shade, in: context)
        }
        for puff in field.puffs {
            let alpha = (1 - puff.age / puff.life) * 0.95
            dot(CGPoint(x: puff.x, y: puff.y), radius: puff.radius, alpha: alpha, shade: shade, in: context)
        }
    }

    private func dot(_ center: CGPoint, radius: CGFloat, alpha: CGFloat, shade: RGBA, in context: CGContext) {
        if !dark {
            // White on a light wallpaper needs a faint cool edge to read.
            let rim = radius + 0.3
            DockWinterGraphics.fillEllipse(in: CGRect(x: center.x + 0.4 - rim, y: center.y + 0.5 - rim, width: rim * 2, height: rim * 2),
                                           shade.opacity(alpha * 0.35), in: context)
        }
        DockWinterGraphics.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2),
                                       RGBA.white.opacity(alpha), in: context)
    }
}
