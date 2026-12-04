import CoreGraphics
import Foundation

/// What a grab on the lights changed. The overlay saves the pattern and counts analytics.
nonisolated enum DockHolidayLightsEvent: Equatable {
    /// A click on the cable's controller: switch between ``DockHolidayLightPattern/cycle`` and
    /// ``DockHolidayLightPattern/twinkle``.
    case togglePattern
    /// The plug came out of the outlet and the lights went dark.
    case unplugged
    /// The plug went back into the outlet and the lights came on.
    case pluggedIn
}

/// Tuned values from the approved mockup (`docs/mockups/dokk-holidays.html`), in points and
/// seconds. Physics constants are per 60 Hz frame, as tuned; ``DockHolidayLights`` rescales them
/// for other frame rates.
nonisolated enum DockHolidayLightsStyle {
    /// How far the cable keeps from glass, snow, and icons.
    static let cableRadius: CGFloat = 1.7
    /// Rest length of one link of the draped cable when it is built.
    static let linkLength: CGFloat = 5
    /// Extra length over the resting contour, so the cable sags a little between contacts.
    static let slack: CGFloat = 1.025
    static let ropeIterations = 12
    static let gravity: CGFloat = 650
    static let ropeDamping: CGFloat = 0.985
    /// Sideways velocity kept per frame by a link that touched something last frame.
    static let contactFriction: CGFloat = 0.7
    /// Settling steps run when the cable is rebuilt, so it appears already at rest.
    static let buildSteps = 90
    /// A magnified icon's rounded top, as a share of its width.
    static let iconContourRatio: CGFloat = 0.225
    /// The pointer pushes the cable within this distance when it moves faster than ``pushSpeed``.
    static let pushRadius: CGFloat = 9
    static let pushSpeed: CGFloat = 60

    static let bulbSpacing: CGFloat = 23
    static let firstBulb: CGFloat = 12
    static let bulbEndInset: CGFloat = 8
    /// Alternating tilt of neighbouring bulbs, in radians.
    static let bulbTilt: CGFloat = 0.22

    /// The pigtail: the loose length of cable from the dock's trailing end to the plug.
    static let pigLinks = 16
    static let pigLinkLength: CGFloat = 4
    static let pigIterations = 10
    static let pigDamping: CGFloat = 0.97
    /// The pigtail point the inline controller sits on (between it and the next one).
    static let controllerIndex = 5
    /// How far a dragged pigtail point may get from the dock, relative to the cable behind it.
    static let reach: CGFloat = 1.06
    /// A pull that stretches the pigtail past this share of its length yanks the plug out.
    static let stretchLimit: CGFloat = 1.22
    /// Dragging the plug this far from the outlet pulls it out.
    static let pullOut: CGFloat = 9
    /// Dropping the plug this close to the outlet plugs it in.
    static let plugIn: CGFloat = 16
    /// The outlet's distance past the last resting surface, at a 48 pt icon.
    static let outletOffset: CGFloat = 36
    /// The outlet's height, as a share of the last resting surface's height.
    static let outletHeight: CGFloat = 0.66
    /// The floor sits this far above the panel's bottom edge.
    static let floorInset: CGFloat = 3

    /// The power-on wave's speed from the plug end, in points per second, and the length of
    /// cable behind its front that flashes brighter than steady.
    static let waveSpeed: CGFloat = 700
    static let flashLength: CGFloat = 70
    static let flashGain: CGFloat = 0.7
    /// How long the lights flicker after the plug comes out.
    static let flickerLength: Double = 0.24

    static let pulseSpeed: CGFloat = 380
    static let pulseLife: Double = 2.2
    static let hoverRadius: CGFloat = 40
    static let hoverGain: CGFloat = 0.5
    /// Seconds per pattern in ``DockHolidayLightPattern/cycle``.
    static let patternLength: Double = 6

    /// Hit radii around the plug, the controller, and the pigtail's links.
    static let plugHit: CGFloat = 13
    static let controllerHit: CGFloat = 10
    static let cableHit: CGFloat = 8
    /// Extra margin on ``DockHolidayLights/hitRects``.
    static let hitMargin: CGFloat = 6
    /// A press that moves less than this is a click.
    static let clickSlop: CGFloat = 4
}

/// The Lichterkette: a string of lights draped along the top of the dock, with a loose pigtail
/// that ends in an inline controller and a plug in an outlet beside the dock.
///
/// A plain value stepped once per frame by the holiday overlay, like ``DockWinterField``. The
/// draped cable and the pigtail are verlet ropes: each point remembers where it was last frame,
/// its velocity is the difference, and a few rounds of distance constraints and collisions per
/// frame pull it back into shape. Coordinates are the dock canvas's, top-left, bottom dock only.
nonisolated struct DockHolidayLights {
    /// One verlet point. `px`/`py` are last frame's position; `contact` marks a point that touched
    /// glass, snow, or an icon in the last step, which damps its next move.
    struct Node {
        var x: CGFloat, y: CGFloat, px: CGFloat, py: CGFloat
        var contact = false

        init(_ x: CGFloat, _ y: CGFloat) {
            self.x = x; self.y = y; px = x; py = y
        }

        var point: CGPoint { CGPoint(x: x, y: y) }
    }

    /// A grab in progress on pigtail point `index`.
    struct Drag {
        var index: Int
        /// Where the pointer is.
        var target: CGPoint
        var start: CGPoint
        /// Where the grabbed point is pinned, after the reach limit.
        var current: CGPoint
        var moved = false
    }

    /// A launch's wave of light, travelling both ways from `x`.
    struct Pulse {
        var x: CGFloat
        var start: Double
    }

    /// A spark from the plug popping in or out.
    struct Spark {
        var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat
        var life: CGFloat, max: CGFloat, phase: CGFloat, speed: CGFloat
    }

    typealias Style = DockHolidayLightsStyle

    /// Whether the plug is in its outlet.
    private(set) var powered = true
    /// When the plug last went in or came out, on ``DockHolidayFrame/time``'s clock.
    private(set) var powerTime: Double = -1e9
    /// The draped cable from the dock's leading end to its trailing end. Empty until the first step.
    private(set) var rope: [Node] = []
    /// The pigtail from the cable's trailing end to the plug.
    private(set) var pig: [Node] = []
    private(set) var drag: Drag?
    private(set) var pulses: [Pulse] = []
    private(set) var sparks: [Spark] = []
    /// Where the outlet is, from the last step.
    private(set) var outlet: CGPoint = .zero
    /// The draped cable's length, from the last step. The power wave runs this far plus the pigtail.
    private(set) var cableLength: CGFloat = 0

    private var span0: CGFloat = 1
    private var rest0: CGFloat = Style.linkLength
    private var floorY: CGFloat = 0
    private var lastEnds: (CGPoint, CGPoint)?
    private var lastSurfaceCount = 0
    private var lastSnowCap = false
    private var lastCanvasHeight: CGFloat = 0
    private var lastDt: CGFloat = 1.0 / 60
    private var lastTime: Double = 0
    private var animates = true
    /// Consecutive frames without visible motion. A pendulum stands still for a moment at the top
    /// of each swing, so one quiet frame is not enough to call the cable settled.
    private var quietFrames = 0
    /// An event that happened inside ``step(_:)``, returned by the next ``grab(_:frame:)``.
    private var pending: DockHolidayLightsEvent?

    private static let quietFramesNeeded = 20
    private static let quietMotion: CGFloat = 0.02

    init() {}

    // MARK: Stepping

    /// Steps rope, pigtail, plug and power transitions. Called every frame while the lights show.
    /// The first call (or a change in surface count, or a big geometry jump) rebuilds the rope at rest.
    ///
    /// With `frame.animates` false, the cable and pigtail are solved to rest in this one call, and
    /// pulses, sparks, and power transitions are skipped.
    mutating func step(_ frame: DockHolidayFrame) {
        lastTime = frame.time
        animates = frame.animates
        guard let ends = Self.ends(frame) else {
            rope = []; pig = []; drag = nil; lastEnds = nil
            return
        }
        outlet = Self.outlet(frame)
        floorY = frame.canvasSize.height - Style.floorInset
        if needsRebuild(frame, ends: ends) { rebuild(frame, ends: ends) }
        lastEnds = ends
        lastSurfaceCount = frame.surfaces.count
        lastSnowCap = frame.snowCap
        lastCanvasHeight = frame.canvasSize.height

        if frame.animates {
            pulses.removeAll { frame.time - $0.start > Style.pulseLife }
            let dt = min(max(frame.dt, 0), 0.05)
            stepSparks(dt: dt)
            guard dt > 0 else { return }
            // Time-corrected verlet: last frame's displacement covered `lastDt`, so scale it to this
            // frame's length. The tuned damping is per 60 Hz frame.
            let ratio = min(4, max(0.25, dt / lastDt))
            lastDt = dt
            let motion = stepAll(frame, ends: ends, dt: dt, ratio: ratio, quiet: false)
            quietFrames = motion < Self.quietMotion ? quietFrames + 1 : 0
        } else {
            pulses.removeAll()
            sparks.removeAll()
            solveToRest(frame, ends: ends)
            quietFrames = Self.quietFramesNeeded
        }
        cableLength = Self.length(rope)
    }

    /// True once rope and pigtail are at rest and no power transition or pulse is running.
    /// Bulbs still twinkle; the overlay keeps frames running for that while `powered`.
    var isSettled: Bool {
        guard !rope.isEmpty else { return true }
        guard drag == nil, quietFrames >= Self.quietFramesNeeded, pulses.isEmpty, sparks.isEmpty else { return false }
        guard animates else { return true }
        let elapsed = lastTime - powerTime
        if powered {
            return CGFloat(elapsed) * Style.waveSpeed > cableLength + pigLength + Style.flashLength
        }
        return elapsed > Style.flickerLength
    }

    /// A launch from the tile centred at canvas x sends a pulse along the cable.
    mutating func pulse(atX x: CGFloat, time: Double) {
        guard animates, !rope.isEmpty else { return }
        if pulses.count >= 8 { pulses.removeFirst() }
        pulses.append(Pulse(x: x, start: time))
    }

    private var pigLength: CGFloat { CGFloat(Style.pigLinks - 1) * Style.pigLinkLength }

    // MARK: Grabbing

    /// Whether a canvas point lands on a part that takes clicks: the controller, the plug, the outlet, or the pigtail cable.
    ///
    /// The outlet counts while the plug is in it; an empty outlet takes no clicks, as in the mockup.
    func hits(_ point: CGPoint) -> Bool { hitIndex(point) != nil }

    /// Handles a press that `hits` accepted, then its moves and release.
    ///
    /// A press and release within ``DockHolidayLightsStyle/clickSlop`` on the controller toggles
    /// the pattern. Dragging the plug more than ``DockHolidayLightsStyle/pullOut`` out of the
    /// outlet, or stretching the pigtail past ``DockHolidayLightsStyle/stretchLimit``, unplugs it;
    /// the stretch is measured in ``step(_:)``, so its `.unplugged` arrives with the next grab
    /// phase. Releasing the plug within ``DockHolidayLightsStyle/plugIn`` of the outlet plugs it in.
    mutating func grab(_ phase: DockHolidayGrabPhase, frame: DockHolidayFrame) -> DockHolidayLightsEvent? {
        let last = Style.pigLinks - 1
        switch phase {
        case .began(let point):
            guard let index = hitIndex(point) else { break }
            drag = Drag(index: index, target: point, start: point, current: pig[index].point)
            quietFrames = 0
        case .moved(let point):
            guard var current = drag else { break }
            current.target = point
            if Self.distance(point, current.start) > Style.clickSlop { current.moved = true }
            drag = current
            if current.index == last, powered, let ends = Self.ends(frame),
               Self.distance(clamped(current, anchor: ends.1), Self.outlet(frame)) > Style.pullOut {
                unplug(time: frame.time)
            }
        case .ended(let point):
            guard var current = drag else { break }
            current.target = point
            if Self.distance(point, current.start) > Style.clickSlop { current.moved = true }
            let socket = Self.outlet(frame)
            let end = Self.ends(frame).map { clamped(current, anchor: $0.1) } ?? point
            if !current.moved, current.index == Style.controllerIndex {
                pending = .togglePattern
            } else if current.index == last, !powered, Self.distance(end, socket) < Style.plugIn {
                plugIn(time: frame.time, at: socket)
            } else if current.index < pig.count {
                // Let go mid-swing: the cable keeps the pointer's momentum.
                let carry = lastDt * 0.8
                pig[current.index].px = pig[current.index].x - frame.pointerVelocity.dx * carry
                pig[current.index].py = pig[current.index].y - frame.pointerVelocity.dy * carry
            }
            drag = nil
            quietFrames = 0
        }
        defer { pending = nil }
        return pending
    }

    /// Click regions in canvas coordinates, generously inflated (≈6 pt) so they are easy to hit.
    /// While a drag is in progress, include a rect around the dragged plug.
    var hitRects: [CGRect] {
        guard pig.count == Style.pigLinks else { return [] }
        let last = Style.pigLinks - 1
        func box(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
            let r = radius + Style.hitMargin
            return CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        }
        var rects = [box(powered ? outlet : pig[last].point, Style.plugHit),
                     box(controllerCenter, Style.controllerHit)]
        for k in 1..<last { rects.append(box(pig[k].point, Style.cableHit)) }
        if let drag {
            // The pointer can outrun the pinned point; keep both and the outlet live while dragging.
            rects.append(box(drag.current, 40))
            rects.append(box(drag.target, 40))
            if drag.index == last { rects.append(box(outlet, Style.plugIn)) }
        }
        return rects
    }

    /// The middle of the inline controller's housing.
    var controllerCenter: CGPoint {
        let k = Style.controllerIndex
        guard pig.count > k + 1 else { return .zero }
        return CGPoint(x: (pig[k].x + pig[k + 1].x) / 2, y: (pig[k].y + pig[k + 1].y) / 2)
    }

    /// The pigtail point a press at `point` takes: the plug first, then the controller, then the
    /// nearest link. Nil off the lights.
    private func hitIndex(_ point: CGPoint) -> Int? {
        guard pig.count == Style.pigLinks else { return nil }
        let last = Style.pigLinks - 1
        // Square distance with the same margin as ``hitRects``, so the panel and the press test agree
        // on the same boxes and a press the panel routes here is never swallowed.
        let margin = Style.hitMargin
        func box(_ a: CGPoint, _ b: CGPoint) -> CGFloat { max(abs(a.x - b.x), abs(a.y - b.y)) }
        if box(point, powered ? outlet : pig[last].point) < Style.plugHit + margin { return last }
        if box(point, controllerCenter) < Style.controllerHit + margin { return Style.controllerIndex }
        var best: Int?
        var bestDistance = Style.cableHit + margin
        for k in 1..<last {
            let d = box(point, pig[k].point)
            if d < bestDistance { bestDistance = d; best = k }
        }
        return best
    }

    /// The grabbed point's position: the pointer, kept above the floor and no farther from the
    /// cable's end than the pigtail behind it can reach.
    private func clamped(_ drag: Drag, anchor: CGPoint) -> CGPoint {
        var tx = drag.target.x, ty = min(floorY, drag.target.y)
        let dx = tx - anchor.x, dy = ty - anchor.y
        let d = max((dx * dx + dy * dy).squareRoot(), 1)
        let reach = max(4, CGFloat(drag.index) * Style.pigLinkLength * Style.reach)
        if d > reach { tx = anchor.x + dx / d * reach; ty = anchor.y + dy / d * reach }
        return CGPoint(x: tx, y: ty)
    }

    // MARK: Power

    private mutating func unplug(time: Double) {
        guard powered else { return }
        powered = false
        powerTime = time
        pending = .unplugged
        if animates { popSparks(at: outlet) }
        // A small kick back along the cable as the plug comes free.
        let last = pig.count - 1
        guard last >= 1 else { return }
        let e = pig[last], f = pig[last - 1]
        let dx = f.x - e.x, dy = f.y - e.y, l = max((dx * dx + dy * dy).squareRoot(), 1)
        pig[last].px = e.x - dx / l * 3
        pig[last].py = e.y - dy / l * 3
    }

    private mutating func plugIn(time: Double, at socket: CGPoint) {
        guard !powered else { return }
        powered = true
        powerTime = time
        pending = .pluggedIn
        if animates { popSparks(at: socket) }
    }

    /// How bright the power state lets a bulb `distance` along the cable from the plug be.
    ///
    /// Plugging in wakes the bulbs in a wave from the plug end at ``DockHolidayLightsStyle/waveSpeed``;
    /// each bulb flashes up to 1.7× as the front passes and settles to 1 over
    /// ``DockHolidayLightsStyle/flashLength``. Unplugging gives one dying flicker over
    /// ``DockHolidayLightsStyle/flickerLength``. Without animation both are instant.
    func powerLevel(distance: CGFloat, time: Double, animates: Bool) -> CGFloat {
        let elapsed = time - powerTime
        if powered {
            guard animates else { return 1 }
            let front = CGFloat(elapsed) * Style.waveSpeed - distance
            if front < 0 { return 0 }
            if front < Style.flashLength { return 1 + Style.flashGain * (1 - front / Style.flashLength) }
            return 1
        }
        if !animates || elapsed > Style.flickerLength { return 0 }
        return elapsed < 0.05 || (elapsed > 0.1 && elapsed < 0.14) ? 0.9 : 0.08
    }

    private mutating func popSparks(at point: CGPoint) {
        for _ in 0..<9 {
            sparks.append(Spark(x: point.x, y: point.y, vx: .random(in: -60...60), vy: .random(in: -90 ... -20),
                                life: 0, max: 0.45, phase: .random(in: 0..<6.28), speed: 8 + .random(in: 0..<12)))
        }
    }

    private mutating func stepSparks(dt: CGFloat) {
        guard !sparks.isEmpty else { return }
        let bottom = floorY + Style.floorInset + 6
        for k in sparks.indices {
            sparks[k].life += dt
            sparks[k].vy += 170 * dt
            sparks[k].vx *= exp(-1.5 * dt)
            sparks[k].x += sparks[k].vx * dt
            sparks[k].y += sparks[k].vy * dt
        }
        sparks.removeAll { $0.life > $0.max || $0.y > bottom }
    }

    // MARK: Geometry

    /// The draped cable's fixed ends: just outside the first and last surfaces, 40% down their sides.
    private static func ends(_ frame: DockHolidayFrame) -> (CGPoint, CGPoint)? {
        guard let first = frame.surfaces.first, let last = frame.surfaces.last,
              first.width > 1, last.width > 1 else { return nil }
        return (CGPoint(x: first.minX - 2, y: first.minY + first.height * 0.4),
                CGPoint(x: last.maxX + 2, y: last.minY + last.height * 0.4))
    }

    /// The outlet beside the trailing end of the resting dock, so magnification does not move it.
    private static func outlet(_ frame: DockHolidayFrame) -> CGPoint {
        guard let surface = frame.restingSurfaces.last ?? frame.surfaces.last else { return .zero }
        let x = min(frame.canvasSize.width - 18, surface.maxX + Style.outletOffset * frame.scale)
        return CGPoint(x: x, y: surface.minY + surface.height * Style.outletHeight)
    }

    private func needsRebuild(_ frame: DockHolidayFrame, ends: (CGPoint, CGPoint)) -> Bool {
        guard !rope.isEmpty, let previous = lastEnds else { return true }
        if frame.surfaces.count != lastSurfaceCount || frame.snowCap != lastSnowCap
            || frame.canvasSize.height != lastCanvasHeight { return true }
        // Magnification moves the ends a few points a frame; a jump means the dock moved or resized.
        let jump: CGFloat = 48
        return Self.distance(ends.0, previous.0) > jump || Self.distance(ends.1, previous.1) > jump
    }

    /// Lays the cable along the resting contour (down the leading side, over the snow or glass
    /// of every surface, down the trailing side), resamples it into even links, and lets it settle.
    private mutating func rebuild(_ frame: DockHolidayFrame, ends: (CGPoint, CGPoint)) {
        let (a, b) = ends
        let first = frame.surfaces[0], last = frame.surfaces[frame.surfaces.count - 1]
        var path: [CGPoint] = [a, CGPoint(x: a.x, y: first.minY + frame.radius(of: first) * 0.5)]
        for (index, surface) in frame.surfaces.enumerated() {
            var lx: CGFloat = 0
            while lx <= surface.width {
                path.append(CGPoint(x: surface.minX + lx, y: frame.snowTop(atX: surface.minX + lx, surface: index) - 2))
                lx += 3
            }
        }
        path.append(CGPoint(x: b.x, y: last.minY + frame.radius(of: last) * 0.5))
        path.append(b)

        var cumulative: [CGFloat] = [0]
        cumulative.reserveCapacity(path.count)
        for k in 1..<path.count { cumulative.append(cumulative[k - 1] + Self.distance(path[k], path[k - 1])) }
        let total = cumulative[cumulative.count - 1]
        let links = max(2, Int((total / Style.linkLength).rounded()))
        var nodes: [Node] = []
        nodes.reserveCapacity(links + 1)
        var j = 1
        for m in 0...links {
            let target = total * CGFloat(m) / CGFloat(links)
            while j < path.count - 1 && cumulative[j] < target { j += 1 }
            let span = cumulative[j] - cumulative[j - 1]
            let u = span > 0 ? (target - cumulative[j - 1]) / span : 0
            nodes.append(Node(path[j - 1].x + (path[j].x - path[j - 1].x) * u, path[j - 1].y + (path[j].y - path[j - 1].y) * u))
        }
        rope = nodes
        span0 = max(1, b.x - a.x)
        rest0 = total / CGFloat(links) * Style.slack
        pig = makePig(from: b)
        drag = nil
        quietFrames = 0
        for _ in 0..<Style.buildSteps { _ = stepAll(frame, ends: ends, dt: 1.0 / 60, ratio: 1, quiet: true) }
    }

    /// A pigtail sagging from the cable's end to the outlet, or to the floor below it when unplugged.
    private func makePig(from anchor: CGPoint) -> [Node] {
        let last = Style.pigLinks - 1
        return (0...last).map { k in
            let u = CGFloat(k) / CGFloat(last)
            if !powered && k == last { return Node(outlet.x - 4, floorY) }
            return Node(anchor.x + (outlet.x - anchor.x) * u, anchor.y + (outlet.y - anchor.y) * u + sin(.pi * u) * 14)
        }
    }

    // MARK: Physics

    /// Solves cable and pigtail to rest without inertia, for frames that do not animate. A held
    /// plug follows the pointer directly.
    private mutating func solveToRest(_ frame: DockHolidayFrame, ends: (CGPoint, CGPoint)) {
        for _ in 0..<240 {
            if stepAll(frame, ends: ends, dt: 1.0 / 60, ratio: 0, quiet: true) < 0.01 { break }
        }
    }

    /// One step of cable and pigtail. `ratio` scales last frame's velocity (0 drops it).
    /// Returns the largest distance any point moved.
    private mutating func stepAll(_ frame: DockHolidayFrame, ends: (CGPoint, CGPoint), dt: CGFloat, ratio: CGFloat, quiet: Bool) -> CGFloat {
        let ropeMotion = Self.stepRope(&rope, frame: frame, ends: ends, rest: rest0 * ((ends.1.x - ends.0.x) / span0),
                                       dt: dt, ratio: ratio, quiet: quiet)
        let pigMotion = stepPig(frame, anchor: ends.1, dt: dt, ratio: ratio)
        return max(ropeMotion, pigMotion)
    }

    /// Steps the draped cable: verlet integration with gravity, an optional shove from a fast
    /// pointer, then ``DockHolidayLightsStyle/ropeIterations`` rounds of link constraints and
    /// collisions. Links resist stretching fully but compressing only at 30%, so the cable folds
    /// and sags like a cord instead of acting as a rod. Both ends stay pinned beside the dock.
    private static func stepRope(_ rope: inout [Node], frame: DockHolidayFrame, ends: (CGPoint, CGPoint), rest: CGFloat,
                                 dt: CGFloat, ratio: CGFloat, quiet: Bool) -> CGFloat {
        let n = rope.count
        guard n >= 2 else { return 0 }
        let (a, b) = ends
        let gravity = Style.gravity * dt * dt
        let damping = pow(Style.ropeDamping, dt * 60) * ratio
        let friction = pow(Style.contactFriction, dt * 60)
        for k in 1..<n - 1 {
            var p = rope[k]
            var vx = (p.x - p.px) * damping
            let vy = (p.y - p.py) * damping
            if p.contact { vx *= friction }
            p.px = p.x; p.py = p.y
            p.x += vx; p.y += vy + gravity
            p.contact = false
            rope[k] = p
        }
        let velocity = frame.pointerVelocity
        if !quiet, let pointer = frame.pointer,
           (velocity.dx * velocity.dx + velocity.dy * velocity.dy).squareRoot() > Style.pushSpeed {
            for k in 1..<n - 1 {
                let d = distance(rope[k].point, pointer)
                guard d < Style.pushRadius else { continue }
                let f = (1 - d / Style.pushRadius) * dt * 0.7
                rope[k].px -= velocity.dx * f
                rope[k].py -= velocity.dy * f
            }
        }
        for _ in 0..<Style.ropeIterations {
            rope[0].x = a.x; rope[0].y = a.y
            rope[n - 1].x = b.x; rope[n - 1].y = b.y
            for k in 0..<n - 1 {
                let dx = rope[k + 1].x - rope[k].x, dy = rope[k + 1].y - rope[k].y
                let d = max((dx * dx + dy * dy).squareRoot(), 1e-4)
                var diff = (d - rest) / d
                if diff < 0 { diff *= 0.3 }
                let ox = dx * diff * 0.5, oy = dy * diff * 0.5
                // A pinned end takes no correction; its neighbour takes the whole of it.
                if k > 0 { rope[k].x += ox; rope[k].y += oy } else { rope[k + 1].x -= ox; rope[k + 1].y -= oy }
                if k + 1 < n - 1 { rope[k + 1].x -= ox; rope[k + 1].y -= oy } else { rope[k].x += ox; rope[k].y += oy }
            }
            for k in 1..<n - 1 { collide(&rope[k], frame: frame) }
        }
        var motion: CGFloat = 0
        for k in 1..<n - 1 { motion = max(motion, abs(rope[k].x - rope[k].px) + abs(rope[k].y - rope[k].py)) }
        return motion
    }

    /// Keeps a cable point out of the glass, on top of the snow cap, and above magnified icons'
    /// rounded tops.
    private static func collide(_ p: inout Node, frame: DockHolidayFrame) {
        let r = Style.cableRadius
        for (index, surface) in frame.surfaces.enumerated() {
            if p.x < surface.minX - 4 || p.x > surface.maxX + 4 || p.y < surface.minY - DockWinterStyle.capDepth - 6
                || p.y > surface.maxY + 4 { continue }
            if pushOut(&p, from: surface, radius: frame.radius(of: surface)) { p.contact = true }
            if frame.snowCap, p.x > surface.minX, p.x < surface.maxX, p.y < surface.minY + surface.height * 0.5 {
                let top = frame.snowTop(atX: p.x, surface: index) - r
                if p.y > top { p.y = top; p.contact = true }
            }
        }
        for icon in frame.icons {
            if p.x < icon.minX || p.x > icon.maxX || p.y < icon.minY - r - 1 || p.y > icon.minY + icon.height * 0.55 { continue }
            let top = icon.minY + DockWinterDrift.edgeY(p.x - icon.minX, width: icon.width,
                                                        radius: icon.width * Style.iconContourRatio) - r
            if p.y > top { p.y = top; p.contact = true }
        }
    }

    /// Pushes `p` out of a rounded rectangle to ``DockHolidayLightsStyle/cableRadius`` from its
    /// edge, along the signed-distance gradient. Returns whether it moved.
    @discardableResult
    private static func pushOut(_ p: inout Node, from rect: CGRect, radius: CGFloat) -> Bool {
        let hw = rect.width / 2 - radius, hh = rect.height / 2 - radius
        let dx = p.x - rect.midX, dy = p.y - rect.midY
        let qx = abs(dx) - hw, qy = abs(dy) - hh
        let nx: CGFloat, ny: CGFloat, d: CGFloat
        if qx > 0 && qy > 0 {
            let l = max((qx * qx + qy * qy).squareRoot(), 1e-4)
            d = l - radius; nx = qx / l * sign(dx); ny = qy / l * sign(dy)
        } else if qx > qy {
            d = qx - radius; nx = sign(dx); ny = 0
        } else {
            d = qy - radius; nx = 0; ny = sign(dy)
        }
        guard d < Style.cableRadius else { return false }
        p.x += nx * (Style.cableRadius - d)
        p.y += ny * (Style.cableRadius - d)
        return true
    }

    /// Steps the pigtail. Point 0 hangs off the cable's end; the last point is the plug, pinned in
    /// the outlet while powered; a grabbed point follows the pointer within its reach.
    ///
    /// The stretch rule: while the plug is in, a pull anywhere on the pigtail that makes the cable
    /// between the grabbed point and the plug longer than ``DockHolidayLightsStyle/stretchLimit``
    /// times its rest length yanks the plug out. Pulling the plug itself out takes
    /// ``DockHolidayLightsStyle/pullOut``.
    private mutating func stepPig(_ frame: DockHolidayFrame, anchor: CGPoint, dt: CGFloat, ratio: CGFloat) -> CGFloat {
        let n = pig.count
        guard n == Style.pigLinks else { return 0 }
        let last = n - 1
        let gravity = Style.gravity * dt * dt
        if var current = drag {
            let target = clamped(current, anchor: anchor)
            if current.index == last, powered, Self.distance(target, outlet) > Style.pullOut { unplug(time: frame.time) }
            current.current = target
            drag = current
        }
        let held = drag?.index
        func pinned(_ k: Int) -> Bool { k == 0 || (k == last && powered) || k == held }

        let damping = pow(Style.pigDamping, dt * 60) * ratio
        for k in 1..<n where !pinned(k) {
            let vx = (pig[k].x - pig[k].px) * damping, vy = (pig[k].y - pig[k].py) * damping
            pig[k].px = pig[k].x; pig[k].py = pig[k].y
            pig[k].x += vx; pig[k].y += vy + gravity
        }
        for _ in 0..<Style.pigIterations {
            pig[0].x = anchor.x + 0.5; pig[0].y = anchor.y
            if powered { pig[last].x = outlet.x; pig[last].y = outlet.y }
            if let drag { pig[drag.index].x = drag.current.x; pig[drag.index].y = drag.current.y }
            for k in 0..<last {
                let wa: CGFloat = pinned(k) ? 0 : 1, wb: CGFloat = pinned(k + 1) ? 0 : 1
                if wa == 0 && wb == 0 { continue }
                let dx = pig[k + 1].x - pig[k].x, dy = pig[k + 1].y - pig[k].y
                let d = max((dx * dx + dy * dy).squareRoot(), 1e-4)
                var c = (d - Style.pigLinkLength) / d
                if c < 0 { c *= 0.3 }
                let f = c / (wa + wb)
                pig[k].x += dx * f * wa; pig[k].y += dy * f * wa
                pig[k + 1].x -= dx * f * wb; pig[k + 1].y -= dy * f * wb
            }
            for k in 1..<n where !pinned(k) {
                if pig[k].y > floorY {
                    pig[k].y = floorY
                    pig[k].px += (pig[k].x - pig[k].px) * 0.4
                }
                for surface in frame.surfaces where pig[k].x > surface.minX - 4 && pig[k].x < surface.maxX + 4
                    && pig[k].y > surface.minY - 4 && pig[k].y < surface.maxY + 4 {
                    Self.pushOut(&pig[k], from: surface, radius: frame.radius(of: surface))
                }
            }
        }
        if let drag, powered, drag.index < last {
            var length: CGFloat = 0
            for k in drag.index..<last { length += Self.distance(pig[k + 1].point, pig[k].point) }
            if length > CGFloat(last - drag.index) * Style.pigLinkLength * Style.stretchLimit { unplug(time: frame.time) }
        }
        var motion: CGFloat = 0
        for k in 1..<n where !pinned(k) { motion = max(motion, abs(pig[k].x - pig[k].px) + abs(pig[k].y - pig[k].py)) }
        return motion
    }

    // MARK: Helpers

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = a.x - b.x, dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }

    private static func length(_ nodes: [Node]) -> CGFloat {
        guard nodes.count > 1 else { return 0 }
        var total: CGFloat = 0
        for k in 1..<nodes.count { total += distance(nodes[k].point, nodes[k - 1].point) }
        return total
    }

    /// `Math.sign`: zero stays zero.
    private static func sign(_ value: CGFloat) -> CGFloat { value > 0 ? 1 : (value < 0 ? -1 : 0) }
}
