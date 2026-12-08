import AppKit
import Observation
import QuartzCore

/// DOKK Winter on one dock, drawn by AppKit layers outside the dock's SwiftUI graph.
///
/// A SwiftUI `TimelineView` in the dock's graph updated and redrew the whole dock on every frame
/// of snow, which cost far more than the snow. Here the view's own display link steps the
/// simulation and repaints only the layers whose content changed, bottom to top:
/// - frost, when the glass resizes, the frost grows, or a melt opens or refreezes;
/// - water on the glass, while there is any;
/// - the snow caps, when a drift, the glass, or the wetness changes;
/// - glints, water off the glass, flakes, and puffs, on every frame.
///
/// Frames follow the SwiftUI scene this replaces: 30 per second while snow falls with the pointer
/// off the dock, the display's rate while the pointer is on it, none while the dock is hidden,
/// under Reduce Motion or Low Power Mode, or once a scene without snowfall settles. A paused
/// scene still draws one frame whenever something it shows changes.
///
/// Lifecycle: the display link exists only while the view is in a window. ``tearDown()`` stops it
/// and the observation of the inputs, and ``DockWinterLayer`` calls it when SwiftUI removes the view.
final class DockWinterLayerView: NSView {
    /// What the dock's SwiftUI graph hands in; everything else is read from ``DockInteraction``
    /// and ``DockWinterHeatMonitor`` on each frame.
    struct Configuration {
        var settings: DockWinterSettings
        var layout: DockGeometry.Layout
        /// Icon sizes the dock is animating toward.
        var sizes: [CGFloat]
        var cornerRadius: CGFloat
        /// False under Reduce Motion or Low Power Mode: one still frame, cap full and frost grown.
        var animates: Bool
        var dark: Bool
    }

    /// What the caps were last drawn from. Equal keys draw equal caps, so the cap bitmap is kept.
    private struct CapKey: Equatable {
        var surfaces: [CGRect]
        var drifts: [DockWinterDrift]
        var wetness: CGFloat
        var cornerRadius: CGFloat
        var dark: Bool
        var scale: CGFloat
    }

    private let interaction: DockInteraction
    private let heatMonitor = DockWinterHeatMonitor.shared
    private let simulation = DockWinterSimulation()
    private var configuration: Configuration

    private let frostView = DockWinterPaintView()
    private let glassWaterView = DockWinterPaintView()
    private let capView = DockWinterPaintView()
    private let topView = DockWinterPaintView()

    private var frost: DockWinterFrostRenderer?
    private var snow: DockWinterRenderer?
    private var water: DockWinterWaterRenderer?
    private var capKey: CapKey?
    private var capImage: (image: CGImage, rect: CGRect)?
    private var showsGlassWater = false

    private var displayLink: CADisplayLink?
    private let frameTarget = DockWinterFrameTarget()
    private var running = false
    private var isTornDown = false
    /// Counts observation registrations. Each ``reevaluate()`` registers anew; only the latest
    /// registration's change callback acts, so stale ones cannot decide twice for one change.
    private var observationGeneration = 0

    init(configuration: Configuration, interaction: DockInteraction) {
        self.configuration = configuration
        self.interaction = interaction
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
        for view in [frostView, glassWaterView, capView, topView] {
            view.frame = bounds
            view.autoresizingMask = [.width, .height]
            addSubview(view)
        }
        frostView.paint = { [unowned self] context in frost?.draw(in: context) }
        glassWaterView.paint = { [unowned self] context in water?.drawOnGlass(in: context) }
        capView.paint = { [unowned self] context in
            guard let capImage else { return }
            DockWinterGraphics.drawImage(capImage.image, in: capImage.rect, context: context)
        }
        topView.paint = { [unowned self] context in
            snow?.drawGlints(in: context)
            water?.drawOffGlass(in: context)
            snow?.drawFlakes(in: context)
        }
        frameTarget.view = self
        // Frost grows in again whenever winter starts showing on this dock.
        simulation.restart(animates: configuration.animates)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var isFlipped: Bool { true }

    /// Never the target of a click: presses reach the tiles and glass below, and the panel turns a
    /// click on the dock into ``DockInteraction/winterTap`` for knocking snow off.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func accessibilityChildren() -> [Any]? { nil }

    /// Takes the dock's latest inputs. A running scene picks them up on its next frame; a paused
    /// one draws a frame now, as the SwiftUI scene redrew when its inputs changed.
    func update(_ configuration: Configuration) {
        self.configuration = configuration
        reevaluate()
    }

    /// Stops frames and input observation for good. Called when SwiftUI dismantles the view.
    func tearDown() {
        isTornDown = true
        displayLink?.invalidate()
        displayLink = nil
        frameTarget.view = nil
    }

    // MARK: Window and display

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        displayLink?.invalidate()
        displayLink = nil
        guard window != nil, !isTornDown else { return }
        // The link follows the screen this view is on, and stops with `invalidate()`. It holds
        // its target strongly, so it targets a small object that holds this view weakly.
        let link = displayLink(target: frameTarget, selector: #selector(DockWinterFrameTarget.step(_:)))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        displayLink = link
        running = false
        reevaluate()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        // Frost bitmaps and the cap bitmap are made at the backing scale.
        capKey = nil
        frost = nil
        reevaluate()
    }

    private var backingScale: CGFloat { window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2 }

    // MARK: Frame policy

    /// Decides whether frames run and how fast, and observes everything that decision and a still
    /// frame read, so a change re-runs it. A paused scene draws one frame each time.
    private func reevaluate() {
        guard !isTornDown else { return }
        observationGeneration &+= 1
        let generation = observationGeneration
        let (shouldRun, fast) = withObservationTracking {
            // Read here so a pointer move, click, scroll, or fresh-snow request wakes a paused
            // scene's still frame, as reading them in the SwiftUI scene's body did.
            _ = interaction.pointer
            _ = interaction.winterTap
            _ = interaction.scrollOffset
            _ = freshSnowSerial
            return frameDecision()
        } onChange: { [weak self] in
            // Fires before the change lands; decide again once it has.
            Task { @MainActor [weak self] in
                guard let self, observationGeneration == generation else { return }
                reevaluate()
            }
        }
        guard let displayLink else { return }
        displayLink.preferredFrameRateRange = fast ? .default : CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30)
        if shouldRun {
            if !running {
                running = true
                displayLink.isPaused = false
            }
        } else {
            running = false
            displayLink.isPaused = true
            renderFrame(at: .now)
        }
    }

    /// The SwiftUI scene's pause rule: frames run while snow falls, the pointer is on the dock, the
    /// Mac's heat moves the snow, or the scene is still settling, and never while hidden or still.
    private func frameDecision() -> (run: Bool, fast: Bool) {
        let bottom = configuration.layout.edge == .bottom
        let snowfall = configuration.settings.snowfall && configuration.animates && bottom
        let pointerInside = interaction.pointerInside
        let heat = heatMonitor.heat
        // A settled scene wakes when the heat moves where the snow would look different: wetter
        // from 50, melting from 70. Below 50 it stays paused, so an idle warm Mac costs nothing.
        let heatMoved = bottom && heat != simulation.steppedHeat && max(heat, simulation.steppedHeat) >= 50
        let paused = !interaction.exposesContent || !configuration.animates
            || (!snowfall && !pointerInside && !heatMoved && simulation.isSettled)
        return (!paused, pointerInside)
    }

    fileprivate func step(_ link: CADisplayLink) {
        guard running else { return }
        // The display link's target time, as a date, like a `TimelineView` entry.
        renderFrame(at: Date(timeIntervalSinceNow: link.targetTimestamp - CACurrentMediaTime()))
    }

    // MARK: Drawing

    private func renderFrame(at date: Date) {
        let configuration = configuration
        let bottom = configuration.layout.edge == .bottom
        let snowfall = configuration.settings.snowfall && configuration.animates && bottom
        let field = simulation.advance(to: date, layout: configuration.layout, targetSizes: configuration.sizes,
                                       cornerRadius: configuration.cornerRadius, pointer: canvasPointer, tap: canvasTap,
                                       snowfall: snowfall, animates: configuration.animates,
                                       heat: bottom ? heatMonitor.heat : 0, timeScale: heatMonitor.timeScale,
                                       freshSnow: freshSnowSerial)
        let scale = backingScale
        let surfaces = simulation.surfaces
        let frost = DockWinterFrostRenderer(surfaces: surfaces, restingWidths: simulation.restingSurfaces.map(\.width),
                                            // Warmth shrinks the frost back toward the corners. Stepped,
                                            // so the frost layer redraws a few times a minute, not every frame.
                                            melts: field.melts, creep: field.creep * (1 - (field.thaw * 40).rounded() / 40),
                                            cornerRadius: configuration.cornerRadius, dark: configuration.dark,
                                            displayScale: scale)
        if frost != self.frost {
            self.frost = frost
            frostView.needsDisplay = true
        }
        // Only a bottom dock has a top edge for snow to rest on; other edges keep the frost.
        guard bottom else {
            if snow != nil || water != nil || capImage != nil {
                snow = nil; water = nil; capImage = nil; capKey = nil; showsGlassWater = false
                for view in [glassWaterView, capView, topView] { view.needsDisplay = true }
            }
            return
        }
        let snow = DockWinterRenderer(field: field, surfaces: surfaces, cornerRadius: configuration.cornerRadius,
                                      dark: configuration.dark, animates: configuration.animates)
        let water = DockWinterWaterRenderer(water: field.water, surfaces: surfaces, cornerRadius: configuration.cornerRadius,
                                            dark: configuration.dark)
        self.snow = snow
        self.water = water
        let capKey = CapKey(surfaces: surfaces, drifts: field.drifts, wetness: field.wetness,
                            cornerRadius: configuration.cornerRadius, dark: configuration.dark, scale: scale)
        if capKey != self.capKey {
            self.capKey = capKey
            capImage = makeCapImage(snow, surfaces: surfaces, scale: scale)
            capView.needsDisplay = true
        }
        if water.hasWaterOnGlass || showsGlassWater { glassWaterView.needsDisplay = true }
        showsGlassWater = water.hasWaterOnGlass
        topView.needsDisplay = true
    }

    /// The caps, drawn once per change into a bitmap over the band they can reach.
    ///
    /// The bitmap's base space is y-up pixels, which the caps' CoreGraphics shadows need; a view's
    /// drawing context does not promise one. The band spans the tallest drift, the glow's reach
    /// above it, and the corner curve, overhang, and contact shadow below the glass's top edge.
    private func makeCapImage(_ snow: DockWinterRenderer, surfaces: [CGRect], scale: CGFloat) -> (image: CGImage, rect: CGRect)? {
        let margin: CGFloat = 16
        let rise = DockWinterStyle.capDepth * DockWinterDrift.maxFill + margin
        let drop = configuration.cornerRadius + DockWinterStyle.overhang + 6 + margin
        let band = surfaces.filter { $0.width > 1 }
            .map { CGRect(x: $0.minX - margin, y: $0.minY - rise, width: $0.width + margin * 2, height: rise + min($0.height, drop)) }
            .reduce(CGRect.null) { $0.union($1) }
        guard !band.isNull else { return nil }
        let rect = band.integral
        guard let context = CGContext(data: nil, width: Int(rect.width * scale), height: Int(rect.height * scale), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: DockWinterGraphics.colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Top-left canvas points, moved so the band's corner is the bitmap's.
        context.translateBy(x: 0, y: rect.height * scale)
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        snow.drawCaps(in: context, scale: scale)
        return context.makeImage().map { ($0, rect) }
    }

    // MARK: Inputs

    private var freshSnowSerial: Int {
        #if DEBUG
        heatMonitor.freshSnowSerial
        #else
        0
        #endif
    }

    /// The pointer moved from panel content coordinates into the scrolled canvas.
    private var canvasPointer: CGPoint? {
        interaction.pointer.map(canvasPoint)
    }

    /// The latest click, moved into the scrolled canvas like the pointer.
    private var canvasTap: DockWinterTap? {
        interaction.winterTap.map { DockWinterTap(serial: $0.serial, point: canvasPoint($0.point)) }
    }

    private func canvasPoint(_ point: CGPoint) -> CGPoint {
        let offset = interaction.scrollOffset
        return configuration.layout.edge.isVertical ? CGPoint(x: point.x, y: point.y - offset) : CGPoint(x: point.x - offset, y: point.y)
    }
}

/// The display link's target. The link retains its target, so this holds the view weakly and the
/// view can go away while a link it has not yet invalidated still exists.
private final class DockWinterFrameTarget: NSObject {
    weak var view: DockWinterLayerView?

    @objc func step(_ link: CADisplayLink) {
        view?.step(link)
    }
}

/// One of the winter layers: a layer-backed, flipped view that draws through `paint` with the
/// canvas's top-left coordinates and repaints only when told to.
private final class DockWinterPaintView: NSView {
    var paint: ((CGContext) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.clear(dirtyRect)
        paint?(context)
    }
}
