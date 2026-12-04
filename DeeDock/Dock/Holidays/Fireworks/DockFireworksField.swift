import CoreGraphics
import Foundation

/// One colour of light, every component from 0 to 1.
nonisolated struct DockFireworksColor: Equatable, Sendable {
    var r: CGFloat
    var g: CGFloat
    var b: CGFloat

    init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
        self.r = r; self.g = g; self.b = b
    }

    /// A colour given in 0–255 components, as the mockup writes them.
    static func bytes(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> DockFireworksColor {
        DockFireworksColor(r / 255, g / 255, b / 255)
    }

    /// Half way to white, the colour of a spark's bright head.
    var head: DockFireworksColor {
        DockFireworksColor(r + (1 - r) * 0.5, g + (1 - g) * 0.5, b + (1 - b) * 0.5)
    }

    static let white = DockFireworksColor(1, 1, 1)
}

/// The fireworks over one display: rockets, sparks, flashes, glow blooms, the year in sparks, and
/// the midnight countdown's clock. A value type stepped by ``step(_:)``, so it can be tested and
/// previewed from a seed without a window.
///
/// Coordinates are the fireworks panel's: points from the display's top-left corner, y down, as in
/// the mockup's canvas. ``DockFireworksController`` converts from AppKit screen coordinates.
///
/// Constants are the ones locked in `docs/mockups/dokk-holidays.html`. The mockup pushes trail
/// history once per frame and was tuned at 60 frames per second, so the view caps its timeline
/// at 60 to keep trail lengths as approved.
nonisolated struct DockFireworksField {
    /// The most rockets in flight at once; further launches are dropped.
    static let maxRockets = 18
    /// The most sparks alive at once; the oldest go first.
    static let maxSparks = 4500
    /// Rocket gravity, in points per second squared.
    static let rocketGravity: CGFloat = 420
    /// Seconds after the countdown starts when the volley fires: midnight.
    static let volleyTime: CGFloat = CGFloat(DockHolidayCalendar.countdownLength)
    /// Seconds after the countdown starts when the new year is written, 1.3 s after midnight.
    static let yearTime: CGFloat = volleyTime + 1.3

    enum Style: CaseIterable {
        case peony, chrysanthemum, willow, ring, crossette, palm
    }

    struct Rocket {
        var position: CGPoint
        var velocity: CGVector
        /// Seconds in flight. Starts negative for a rocket that waits its turn in a volley.
        var age: CGFloat
        var tint: DockHolidayTint
        /// The countdown volley's smaller bursts: 70 peony sparks.
        var small: Bool
        /// Spark count multiplier, 0.5 in Low Power Mode.
        var amount: CGFloat
        /// Fractional exhaust sparks owed, so exhaust does not depend on the frame rate.
        var exhaust: CGFloat = 0
    }

    /// A spark that flies to a point of the year's text, holds there twinkling, then falls.
    struct Formation {
        var start: CGPoint
        var target: CGPoint
        var phase: CGFloat
        var released = false
    }

    struct Spark {
        var position: CGPoint
        var velocity: CGVector
        /// Seconds alive. Negative for a year spark that has not set off yet.
        var life: CGFloat = 0
        var maxLife: CGFloat
        var color: DockFireworksColor
        /// Velocity decay per second, applied as `exp(-drag * dt)`.
        var drag: CGFloat = 1.6
        var gravity: CGFloat = 60
        /// Positions kept for the trail, newest first. One frame per position.
        var trailLength = 7
        var size: CGFloat = 1.7
        /// Flickers near the end of its life.
        var crackles = false
        /// The current crackle dimming, 1 or 0.15, rolled each step.
        var crackle: CGFloat = 1
        /// A crossette star splits into four at this age.
        var splitAt: CGFloat?
        /// A chrysanthemum star sheds glowing embers.
        var sheds = false
        var formation: Formation?
        var trail: [CGPoint] = []
    }

    struct Flash {
        var center: CGPoint
        var color: DockFireworksColor
        var age: CGFloat = 0
    }

    /// A soft glow at a tile, Reduce Motion's stand-in for a rocket.
    struct Bloom {
        var center: CGPoint
        var tint: DockHolidayTint
        var age: CGFloat = 0
    }

    /// One tile the midnight volley fires from.
    struct Source {
        var point: CGPoint
        var tint: DockHolidayTint
    }

    struct Countdown {
        /// The dock's glass, which the digits are centred above.
        var glass: CGRect
        var tiles: [Source]
        /// Offsets of the year's lit pixels from the text's centre.
        var yearPoints: [CGPoint]
        var yearCenter: CGPoint
        /// Seconds since 23:59:50.
        var elapsed: CGFloat
        /// False with Reduce Motion: digits only, no volley and no year in sparks.
        var motion: Bool
        var amount: CGFloat
        var fired = false
        var wroteYear = false
    }

    /// One countdown digit as the view draws it.
    struct Digit: Equatable {
        var value: Int
        /// The digit's centre in panel coordinates.
        var center: CGPoint
        var opacity: CGFloat
        var scale: CGFloat
    }

    private(set) var rockets: [Rocket] = []
    private(set) var sparks: [Spark] = []
    private(set) var flashes: [Flash] = []
    private(set) var blooms: [Bloom] = []
    private(set) var countdown: Countdown?
    /// Seconds stepped so far, for twinkles.
    private(set) var time: CGFloat = 0
    /// The canvas, the display's size in points. Rockets aim inside it.
    var size: CGSize
    private var random: DockWinterRandom

    init(size: CGSize, seed: UInt64) {
        self.size = size
        random = DockWinterRandom(seed: seed)
    }

    /// Whether anything is left to draw or wait for. The panel goes away once this is false.
    var isAlive: Bool {
        !rockets.isEmpty || !sparks.isEmpty || !flashes.isEmpty || !blooms.isEmpty || countdown != nil
    }

    // MARK: Launching

    /// Fires one rocket from `point`, a tile's top centre.
    /// - Parameters:
    ///   - delay: Seconds before it leaves the tile.
    ///   - apexY: Where it bursts, in points below the display's top. Random 80–310 when nil.
    ///   - targetX: Where it drifts to. Within 280 pt of `point` when nil. Kept 100 pt from the edges.
    ///   - small: A countdown volley rocket, with a smaller peony burst.
    ///   - amount: Spark count multiplier, 0.5 in Low Power Mode.
    ///   - volley: A midnight volley rocket, which every tile gets however many are in flight.
    /// - Returns: False when ``maxRockets`` are already in flight and the rocket was dropped.
    @discardableResult
    mutating func fire(from point: CGPoint, tint: DockHolidayTint, delay: CGFloat = 0, apexY: CGFloat? = nil,
                       targetX: CGFloat? = nil, small: Bool = false, amount: CGFloat = 1, volley: Bool = false) -> Bool {
        guard volley || rockets.count < Self.maxRockets else { return false }
        let apex = apexY ?? rand(80, 310)
        let g = Self.rocketGravity
        // Launch speed that reaches the apex exactly; at least 60 pt of climb on a short display.
        let vy = -sqrt(2 * g * max(60, point.y - apex))
        let flight = -vy / g
        let lower: CGFloat = 100, upper = max(lower, size.width - 100)
        let tx = min(max(targetX ?? point.x + rand(-280, 280), lower), upper)
        rockets.append(Rocket(position: point, velocity: CGVector(dx: (tx - point.x) / flight, dy: vy),
                              age: -delay, tint: tint, small: small, amount: amount))
        return true
    }

    /// Reduce Motion's launch: a short soft glow at `center` instead of a rocket.
    mutating func bloom(at center: CGPoint, tint: DockHolidayTint) {
        blooms.append(Bloom(center: center, tint: tint))
    }

    /// Starts the midnight countdown.
    /// - Parameters:
    ///   - glass: The dock's glass in panel coordinates.
    ///   - tiles: Every tile the volley fires from, in dock order.
    ///   - yearPoints: The new year's lit pixels, from ``DockFireworksYearGlyphs``.
    ///   - elapsed: Seconds already past 23:59:50, when the countdown starts late.
    ///   - motion: False with Reduce Motion, which shows the digits only.
    mutating func startCountdown(glass: CGRect, tiles: [Source], yearPoints: [CGPoint], elapsed: CGFloat,
                                 motion: Bool, amount: CGFloat = 1) {
        // The mockup writes the year centred on the dock, 215 pt below the top of its stage.
        let center = CGPoint(x: min(max(glass.midX, 300), max(300, size.width - 300)), y: min(215, size.height / 2))
        countdown = Countdown(glass: glass, tiles: tiles, yearPoints: yearPoints, yearCenter: center,
                              elapsed: elapsed, motion: motion, amount: amount)
    }

    /// The countdown digit to show now, or nil outside the ten seconds before midnight.
    var digit: Digit? {
        guard let countdown, countdown.elapsed >= 0, countdown.elapsed < Self.volleyTime else { return nil }
        let t = countdown.elapsed
        let fraction = t - floor(t)
        // Each second fades in over 0.12 s and out over its last 0.2 s.
        let opacity = fraction < 0.12 ? fraction / 0.12 : fraction > 0.8 ? (1 - fraction) / 0.2 : 1
        // And settles from 1.25× to 1× over its first quarter, ease-out. Reduce Motion keeps 1×.
        let settle = min(1, fraction / 0.25)
        let scale = countdown.motion ? 1.25 - 0.25 * settle * (2 - settle) : 1
        // About 80 pt of air between the 84 pt digits and the glass at rest size.
        let center = CGPoint(x: countdown.glass.midX, y: countdown.glass.minY - 120)
        return Digit(value: Int(Self.volleyTime) - Int(floor(t)), center: center, opacity: opacity, scale: scale)
    }

    // MARK: Stepping

    /// Advances everything by `dt` seconds.
    mutating func step(_ dt: CGFloat) {
        guard dt > 0 else { return }
        time += dt
        stepCountdown(dt)
        stepRockets(dt)
        flashes = flashes.compactMap { flash in
            var flash = flash
            flash.age += dt
            return flash.age > 0.6 ? nil : flash
        }
        stepSparks(dt)
        blooms = blooms.compactMap { bloom in
            var bloom = bloom
            bloom.age += dt
            return bloom.age > 0.8 ? nil : bloom
        }
    }

    private mutating func stepCountdown(_ dt: CGFloat) {
        guard var countdown else { return }
        countdown.elapsed += dt
        if countdown.elapsed >= Self.volleyTime, !countdown.fired {
            countdown.fired = true
            if countdown.motion { fireVolley(countdown) }
        }
        if countdown.elapsed >= Self.yearTime, !countdown.wroteYear {
            countdown.wroteYear = true
            if countdown.motion { writeYear(countdown) }
        }
        let done = countdown.motion ? countdown.wroteYear : countdown.fired
        self.countdown = done ? nil : countdown
    }

    /// Midnight: one small rocket from every tile, 0.06 s apart, fanned across the display.
    private mutating func fireVolley(_ countdown: Countdown) {
        let count = countdown.tiles.count
        // The mockup spreads targets over 150…1130 of its 1280 pt stage.
        let left = size.width * 150 / 1280, span = size.width * 980 / 1280
        for (index, tile) in countdown.tiles.enumerated() {
            let k = CGFloat(index)
            fire(from: tile.point, tint: tile.tint, delay: k * 0.06,
                 apexY: 70 + CGFloat(index % 4) * 45 + rand(0, 30),
                 targetX: left + k * (span / CGFloat(max(1, count - 1))) + rand(-30, 30),
                 small: true, amount: countdown.amount, volley: true)
        }
    }

    /// The new year in sparks: each lit pixel gets a spark that flies there from just below the
    /// text, twinkles until 2.6 s, then drifts down and fades by 4.2 s.
    private mutating func writeYear(_ countdown: Countdown) {
        let origin = CGPoint(x: countdown.yearCenter.x, y: countdown.yearCenter.y + 35)
        for point in countdown.yearPoints {
            let target = CGPoint(x: countdown.yearCenter.x + point.x + rand(-1, 1),
                                 y: countdown.yearCenter.y + point.y + rand(-1, 1))
            let start = CGPoint(x: origin.x + rand(-10, 10), y: origin.y + rand(-10, 10))
            let gold = unit() < 0.7
            let delay = unit() * 0.15
            let phase = unit() * 6.28
            sparks.append(Spark(position: origin, velocity: .zero, life: -delay, maxLife: 4.2,
                                color: gold ? .bytes(255, 206, 110) : .bytes(255, 250, 235),
                                trailLength: 5, size: 1.5,
                                formation: Formation(start: start, target: target, phase: phase)))
        }
        flashes.append(Flash(center: origin, color: .bytes(255, 220, 150)))
    }

    private mutating func stepRockets(_ dt: CGFloat) {
        var index = rockets.count - 1
        while index >= 0 {
            var rocket = rockets[index]
            rocket.age += dt
            guard rocket.age >= 0 else { rockets[index] = rocket; index -= 1; continue }
            rocket.velocity.dy += Self.rocketGravity * dt
            rocket.position.x += rocket.velocity.dx * dt
            rocket.position.y += rocket.velocity.dy * dt
            // Two exhaust sparks per 60 Hz frame, one in Low Power Mode.
            rocket.exhaust += dt * 120 * rocket.amount
            while rocket.exhaust >= 1 {
                rocket.exhaust -= 1
                let position = CGPoint(x: rocket.position.x + rand(-1, 1), y: rocket.position.y + 2)
                let velocity = CGVector(dx: rand(-14, 14) - rocket.velocity.dx * 0.1, dy: rand(0, 30))
                let life = rand(0.3, 0.6)
                sparks.append(Spark(position: position, velocity: velocity, maxLife: life, color: .bytes(255, 180, 92),
                                    drag: 2, gravity: 60, trailLength: 2, size: 1))
            }
            // Bursts at the top of its arc.
            if rocket.velocity.dy >= -8 {
                rockets.remove(at: index)
                explode(rocket)
            } else {
                rockets[index] = rocket
            }
            index -= 1
        }
    }

    private mutating func explode(_ rocket: Rocket) {
        let count = Int(((rocket.small ? 70 : rand(90, 150)) * rocket.amount).rounded())
        // Peony is listed twice, so it comes up twice as often, as in the mockup.
        let styles: [Style] = [.peony, .peony, .chrysanthemum, .willow, .ring, .crossette, .palm]
        let style: Style = rocket.small ? .peony : styles[min(styles.count - 1, Int(unit() * 7))]
        let accent: DockFireworksColor = unit() < 0.5 ? .bytes(255, 246, 224) : .bytes(255, 226, 160)
        let origin = rocket.position

        /// Adds one star with the mockup's defaults, which `adjust` may override.
        func star(_ vx: CGFloat, _ vy: CGFloat, _ adjust: (inout Spark) -> Void = { _ in }) {
            let maxLife = rand(1.2, 2.2)
            let color = unit() < 0.72 ? tintColor(rocket.tint) : accent
            var spark = Spark(position: origin, velocity: CGVector(dx: vx, dy: vy), maxLife: maxLife, color: color,
                              crackles: unit() < 0.3)
            adjust(&spark)
            sparks.append(spark)
        }

        switch style {
        case .ring:
            let tilt = rand(0.3, 1), rotation = unit() * 3.14
            for k in 0..<max(count, 0) {
                let a = CGFloat(k) / CGFloat(count) * 6.2832
                let ux = cos(a) * 150, uy = sin(a) * 150 * tilt
                star(ux * cos(rotation) - uy * sin(rotation), ux * sin(rotation) + uy * cos(rotation))
            }
        case .willow:
            for _ in 0..<max(count, 0) {
                let a = unit() * 6.2832, z = acos(rand(-1, 1)), v = 125 * sin(z)
                let life = rand(2.6, 3.4)
                star(cos(a) * v, sin(a) * v) {
                    $0.color = .bytes(255, 205, 110); $0.drag = 1.3; $0.gravity = 40; $0.maxLife = life
                    $0.trailLength = 16; $0.size = 1.1; $0.crackles = false
                }
            }
        case .palm:
            for k in 0..<7 {
                let a = -CGFloat.pi / 2 + (CGFloat(k) - 3) * 0.42 + rand(-0.08, 0.08), v = rand(160, 190)
                star(cos(a) * v, sin(a) * v) {
                    $0.drag = 1; $0.gravity = 70; $0.trailLength = 16; $0.size = 2.2; $0.maxLife = 2.2
                }
            }
            for _ in 0..<max(count / 2, 0) {
                let a = unit() * 6.2832, v = rand(30, 80)
                star(cos(a) * v, sin(a) * v) {
                    $0.color = .bytes(255, 215, 140); $0.size = 1; $0.maxLife = 1.2
                }
            }
        case .crossette:
            for k in 0..<10 {
                let a = CGFloat(k) / 10 * 6.2832
                star(cos(a) * 135, sin(a) * 135) { $0.splitAt = 0.55; $0.trailLength = 8; $0.size = 1.8 }
            }
        case .peony, .chrysanthemum:
            let chrysanthemum = style == .chrysanthemum
            for _ in 0..<max(count, 0) {
                // A uniform direction on a sphere seen from the side, so the burst reads as round.
                let a = unit() * 6.2832, z = acos(rand(-1, 1)), v = rand(160, 185) * sin(z)
                star(cos(a) * v, sin(a) * v) {
                    if chrysanthemum { $0.trailLength = 10; $0.sheds = true }
                }
            }
        }
        let flashColor: DockFireworksColor
        switch rocket.tint {
        case .rainbow: flashColor = .white
        case .rgb(let r, let g, let b): flashColor = DockFireworksColor(r, g, b)
        }
        flashes.append(Flash(center: origin, color: flashColor))
    }

    private mutating func stepSparks(_ dt: CGFloat) {
        var born: [Spark] = []
        var kept: [Spark] = []
        kept.reserveCapacity(sparks.count)
        for var spark in sparks {
            spark.life += dt
            if spark.life > spark.maxLife { continue }
            if var formation = spark.formation {
                let u = max(0, spark.life)
                if u < 0.9 {
                    // Cubic ease-out from the start to the text's pixel.
                    let e = 1 - pow(1 - u / 0.9, 3)
                    spark.position = CGPoint(x: formation.start.x + (formation.target.x - formation.start.x) * e,
                                             y: formation.start.y + (formation.target.y - formation.start.y) * e)
                } else if u < 2.6 {
                    spark.position = CGPoint(x: formation.target.x + sin(time * 9 + formation.phase) * 0.4,
                                             y: formation.target.y)
                } else {
                    if !formation.released {
                        formation.released = true
                        spark.velocity = CGVector(dx: rand(-12, 12), dy: rand(-14, 4))
                        spark.formation = formation
                    }
                    spark.velocity.dy += 40 * dt
                    spark.position.x += spark.velocity.dx * dt
                    spark.position.y += spark.velocity.dy * dt
                }
            } else {
                let decay = exp(-spark.drag * dt)
                spark.velocity.dx *= decay
                spark.velocity.dy = spark.velocity.dy * decay + spark.gravity * dt
                spark.position.x += spark.velocity.dx * dt
                spark.position.y += spark.velocity.dy * dt
            }
            spark.trail.insert(spark.position, at: 0)
            if spark.trail.count > spark.trailLength { spark.trail.removeLast(spark.trail.count - spark.trailLength) }
            if let split = spark.splitAt, spark.life > split {
                let a0 = atan2(spark.velocity.dy, spark.velocity.dx)
                for q in 0..<4 {
                    let a = a0 + CGFloat(q) * .pi / 2 + .pi / 4
                    born.append(Spark(position: spark.position,
                                      velocity: CGVector(dx: cos(a) * 75 + spark.velocity.dx * 0.3,
                                                         dy: sin(a) * 75 + spark.velocity.dy * 0.3),
                                      maxLife: rand(0.8, 1.2), color: spark.color, drag: 1.8, gravity: 60,
                                      trailLength: 6, size: 1.2))
                }
                continue
            }
            // A quarter of 60 Hz frames shed an ember: 15 per second.
            if spark.sheds, unit() < 15 * dt {
                born.append(Spark(position: spark.position, velocity: .zero, maxLife: 0.5, color: .bytes(255, 233, 176),
                                  drag: 2, gravity: 40, trailLength: 1, size: 0.8))
            }
            if spark.crackles, spark.life / spark.maxLife > 0.6 {
                spark.crackle = unit() < 0.45 ? 1 : 0.15
            }
            kept.append(spark)
        }
        kept.append(contentsOf: born)
        if kept.count > Self.maxSparks { kept.removeFirst(kept.count - Self.maxSparks) }
        sparks = kept
    }

    /// A spark's colour from a rocket's tint. A rainbow tint gives every spark its own hue.
    private mutating func tintColor(_ tint: DockHolidayTint) -> DockFireworksColor {
        let c = tint.resolved(random: unit())
        return DockFireworksColor(c.r, c.g, c.b)
    }

    // MARK: Randomness

    private mutating func unit() -> CGFloat { random.unit() }

    private mutating func rand(_ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        lower + random.unit() * (upper - lower)
    }

    /// A spark's brightness now, from 0 to 1. Year sparks twinkle while they hold the text and
    /// fade linearly once they fall; others fade as `1 - (life/max)^1.6`, crackling near the end.
    func alpha(of spark: Spark) -> CGFloat {
        if let formation = spark.formation {
            return spark.life < 2.6 ? 0.75 + 0.25 * sin(time * 12 + formation.phase)
                : max(0, 1 - (spark.life - 2.6) / (spark.maxLife - 2.6))
        }
        let life = max(0, spark.life / spark.maxLife)
        return max(0, 1 - pow(life, 1.6)) * spark.crackle
    }
}
