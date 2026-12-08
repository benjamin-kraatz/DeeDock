import AppKit
import Observation
import QuartzCore

/// DOKK Holidays on one dock, drawn by an AppKit layer outside the dock's SwiftUI graph.
///
/// A SwiftUI `TimelineView` in the dock's graph updated and redrew the whole dock on every frame
/// of flicker and twinkle. Here the view's own display link steps ``DockHolidaySimulation`` and
/// draws the parts into a bitmap, whose image becomes one layer's contents as it is: no view
/// draws it again into a backing store.
///
/// Frames follow the SwiftUI scene this replaces: 30 per second while a flame flickers, powered
/// lights twinkle, glitter glints, or the fuse burns; the display's rate while the pointer is on
/// the dock or the plug is held; none while the dock is hidden, or under Reduce Motion or Low
/// Power Mode unless the plug is held. A paused scene still draws one frame whenever something
/// it shows changes.
///
/// Lifecycle: the display link exists only while the view is in a window. ``tearDown()`` stops it
/// and the observation of the inputs, and ``DockHolidayOverlay`` calls it when SwiftUI removes the view.
final class DockHolidayLayerView: NSView {
    /// What the dock's SwiftUI graph hands in; everything else is read from ``DockInteraction`` on each frame.
    struct Configuration {
        var settings: DockWinterSettings
        var layout: DockGeometry.Layout
        /// Icon sizes the dock is animating toward.
        var sizes: [CGFloat]
        /// One per entry of `sizes`.
        var tiles: [DockHolidayIcon]
        var cornerRadius: CGFloat
        /// False under Reduce Motion or Low Power Mode: one still frame.
        var animates: Bool
        var dark: Bool
    }

    private let interaction: DockInteraction
    private let simulation = DockHolidaySimulation()
    private var configuration: Configuration
    /// Shows each frame's image. A plain sublayer rather than the view's own backing layer,
    /// which AppKit manages; Core Animation shows its contents upright in the flipped view.
    private let contentLayer = CALayer()

    /// Two bitmaps drawn into in turn. The frame on screen holds an image of one while the next
    /// frame draws into the other, so CoreGraphics never copies a bitmap an image still shares.
    private var buffers: [CGContext] = []
    private var bufferIndex = 0
    private let cache = DockHolidayCanvasCache()

    private var displayLink: CADisplayLink?
    private let frameTarget = DockHolidayFrameTarget()
    private var running = false
    private var runningFast = false
    private var isTornDown = false
    /// Whether an observation of the inputs is armed, as in ``DockWinterLayerView``: one at a time.
    private var observing = false

    init(configuration: Configuration, interaction: DockInteraction) {
        self.configuration = configuration
        self.interaction = interaction
        super.init(frame: .zero)
        wantsLayer = true
        setAccessibilityElement(false)
        // A new frame replaces the image at once; implicit animations would crossfade it.
        contentLayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "contentsScale": NSNull()]
        contentLayer.contentsGravity = .resize
        layer?.addSublayer(contentLayer)
        frameTarget.view = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var isFlipped: Bool { true }

    /// Never the target of a click: the panel routes presses on the published hit rects into
    /// ``DockInteraction/holidayGrab``.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func accessibilityChildren() -> [Any]? { nil }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        contentLayer.frame = bounds
    }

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
        contentLayer.contentsScale = backingScale
        // The link follows the screen this view is on, and stops with `invalidate()`. It holds
        // its target strongly, so it targets a small object that holds this view weakly.
        let link = displayLink(target: frameTarget, selector: #selector(DockHolidayFrameTarget.step(_:)))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        displayLink = link
        running = false
        reevaluate()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        // The bitmaps are made at the backing scale and in the display's color space.
        buffers = []
        contentLayer.contentsScale = backingScale
        reevaluate()
    }

    private var backingScale: CGFloat { window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2 }

    // MARK: Frame policy

    /// Decides whether frames run and how fast, and observes everything that decision and a still
    /// frame read, so a change re-runs it. A paused scene draws one frame each time.
    private func reevaluate() {
        guard !isTornDown else { return }
        let inputs = { [self] () -> (run: Bool, fast: Bool) in
            // Read here so a pointer move, press, launch, or scroll wakes a paused scene's still
            // frame, as reading them in the SwiftUI scene's body did.
            _ = interaction.pointer
            _ = interaction.holidayGrab
            _ = interaction.holidayLaunch
            _ = interaction.scrollOffset
            return frameDecision(today(at: .now))
        }
        var decision: (run: Bool, fast: Bool)
        if observing {
            decision = inputs()
        } else {
            observing = true
            decision = withObservationTracking(inputs) { [weak self] in
                // Fires before the change lands; decide again once it has.
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    observing = false
                    reevaluate()
                }
            }
        }
        guard let displayLink else { return }
        if !decision.run {
            // A paused scene draws the change that woke it. That frame can pick up a press on the
            // plug, which keeps frames running under Reduce Motion, so decide once more after it.
            decision = frameDecision(renderFrame(at: .now))
        }
        runningFast = decision.fast
        displayLink.preferredFrameRateRange = decision.fast ? .default : CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30)
        if decision.run {
            if !running {
                running = true
                displayLink.isPaused = false
            }
        } else {
            running = false
            displayLink.isPaused = true
        }
    }

    /// The SwiftUI scene's pause rule. Whether the plug is held or powered and whether the scene
    /// has settled come from the simulation, which no observation covers, so ``step(_:)`` checks
    /// this again after every frame.
    private func frameDecision(_ today: Today) -> (run: Bool, fast: Bool) {
        let effects = today.effects
        // Flames, bulbs, glints, and the fuse change every frame on their own.
        let continuous = effects.candles > 0 || (effects.lights && simulation.lightsPowered) || effects.glitter
            || today.countdown != nil
        let fast = interaction.pointerInside || simulation.isDragging
        let paused = !interaction.exposesContent || (!configuration.animates && !simulation.isDragging)
            || (!continuous && !fast && simulation.isSettled)
        return (!paused, fast)
    }

    fileprivate func step(_ link: CADisplayLink) {
        guard running else { return }
        // The display link's target time, as a date, like a `TimelineView` entry.
        let date = Date(timeIntervalSinceNow: link.targetTimestamp - CACurrentMediaTime())
        let decision = frameDecision(renderFrame(at: date))
        if !decision.run || decision.fast != runningFast { reevaluate() }
    }

    // MARK: Drawing

    /// Steps the simulation to `date` and shows the frame.
    /// - Returns: The day's effects at `date`, for the frame policy.
    @discardableResult
    private func renderFrame(at date: Date) -> Today {
        let configuration = configuration
        let today = today(at: date)
        let effects = today.effects
        let frame = simulation.advance(to: date, effects: effects, countdown: today.countdown,
                                       layout: configuration.layout, targetSizes: configuration.sizes, tiles: configuration.tiles,
                                       cornerRadius: configuration.cornerRadius, interaction: interaction,
                                       snowCap: DockWinterSeason.isActive(configuration.settings.mode, on: date),
                                       animates: configuration.animates, dark: configuration.dark)
        let renderer = simulation.renderer(effects: effects, pattern: configuration.settings.lightPattern, frame: frame)
        guard let context = nextBuffer() else { return today }
        let canvas = CGRect(origin: .zero, size: configuration.layout.canvasSize)
        context.clear(canvas)
        renderer.draw(in: DockHolidayCanvas(context: context, scale: backingScale, cache: cache))
        contentLayer.contents = context.makeImage()
        return today
    }

    /// The bitmap to draw the next frame into, made anew when the canvas, the scale, or the
    /// display's color space changes.
    ///
    /// The bitmaps use the window's color space and Core Animation's native pixel layout, so the
    /// layer takes each image as it is. An sRGB image cost Core Animation a color conversion of
    /// the whole canvas on the main thread every frame. The parts' sRGB colors convert per fill.
    private func nextBuffer() -> CGContext? {
        let size = configuration.layout.canvasSize, scale = backingScale
        let width = Int((size.width * scale).rounded()), height = Int((size.height * scale).rounded())
        guard width > 0, height > 0 else { return nil }
        let space = window?.colorSpace?.cgColorSpace ?? DockWinterGraphics.colorSpace
        if buffers.count != 2 || buffers[0].width != width || buffers[0].height != height || buffers[0].colorSpace != space {
            buffers = (0..<2).compactMap { _ in
                guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: space,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                                  | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
                // Top-left canvas points in user space; base space stays y-up pixels for shadows.
                context.translateBy(x: 0, y: CGFloat(height))
                context.scaleBy(x: scale, y: -scale)
                return context
            }
            guard buffers.count == 2 else { buffers = []; return nil }
        }
        bufferIndex ^= 1
        return buffers[bufferIndex]
    }

    /// The holiday effects at one moment, looked up once per frame.
    private struct Today {
        var effects: DockHolidayEffects
        /// 0 to 1 through the countdown's ten seconds on 31 December, nil outside them.
        var countdown: Double?
    }

    private func today(at date: Date) -> Today {
        let effects = DockHolidayCalendar.effects(on: date)
        guard effects.countdown, let countdown = DockHolidayCalendar.countdown(forYearOf: date) else {
            return Today(effects: effects, countdown: nil)
        }
        let elapsed = date.timeIntervalSince(countdown.start)
        guard elapsed >= 0, elapsed < DockHolidayCalendar.countdownLength else { return Today(effects: effects, countdown: nil) }
        return Today(effects: effects, countdown: elapsed / DockHolidayCalendar.countdownLength)
    }
}

/// The display link's target. The link retains its target, so this holds the view weakly.
private final class DockHolidayFrameTarget: NSObject {
    weak var view: DockHolidayLayerView?

    @objc func step(_ link: CADisplayLink) {
        view?.step(link)
    }
}
