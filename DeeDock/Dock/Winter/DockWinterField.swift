import CoreGraphics

/// One frame's inputs to the winter simulation, all in the dock canvas's top-left coordinates.
nonisolated struct DockWinterInputs {
    /// Glass surfaces in island order: one per island, or the single surface.
    var surfaces: [CGRect]
    var cornerRadius: CGFloat
    /// Icon squares at their current, possibly magnified, size.
    var icons: [CGRect]
    /// The pointer, or nil when it is off the dock.
    var pointer: CGPoint?
    /// Whether the cap and snowfall apply. Only a bottom dock has a top edge for snow to rest on;
    /// other edges show frost only.
    var holdsSnow: Bool
    var snowfall: Bool
    /// Whether motion runs at all. False draws a still, full cap and grown frost.
    var animates: Bool
    var canvasSize: CGSize
    /// A click on the dock this frame, in canvas coordinates. It knocks the snow off above the
    /// clicked icon, so docks without enough magnification to reach the rim can clear it too.
    var tap: CGPoint? = nil
    /// The Mac's heat, 0 to 100, from ``DockWinterHeatMonitor``. Snow melts above
    /// ``DockWinterHeat/meltThreshold``.
    var heat: CGFloat = 0
    /// Multiplier on melt and regrowth rates; 10 in debug's fast mode, otherwise 1.
    var timeScale: CGFloat = 1
}

/// The winter state for one dock: drifts, falling flakes, knocked-off puffs, and frost growth.
///
/// A plain value advanced once per animation frame by ``DockWinterSimulation``. It never touches
/// views, so the drawing code reads a consistent snapshot and tests can step it directly.
nonisolated struct DockWinterField {
    /// A falling flake. `top` is the band's top edge, where the flake is still invisible, and
    /// `fade` the distance below it over which the flake reaches full opacity.
    struct Flake {
        var x: CGFloat, y: CGFloat, radius: CGFloat, speed: CGFloat
        var phase: CGFloat, sway: CGFloat, amplitude: CGFloat, alpha: CGFloat, top: CGFloat, fade: CGFloat
    }

    struct Puff {
        var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, radius: CGFloat, age: CGFloat, life: CGFloat
    }

    /// A clear patch in one surface's frost, in that surface's own coordinates.
    struct Melt: Equatable {
        var center = CGPoint.zero
        var amount: CGFloat = 0
    }

    private(set) var drifts: [DockWinterDrift] = []
    private(set) var melts: [Melt] = []
    private(set) var flakes: [Flake] = []
    private(set) var puffs: [Puff] = []
    /// Frost growth, 0 to 1.
    private(set) var creep: CGFloat = 0
    /// Seconds since the field started, for glints.
    private(set) var time: Double = 0
    /// Clicks that knocked snow off, for the owner to report. Never reset.
    private(set) var knockCount = 0
    /// The heat the snow has warmed to, trailing the Mac's heat with ``DockWinterHeat/warmUp``
    /// and ``DockWinterHeat/coolDown`` lags.
    private(set) var warmth: CGFloat = 0
    /// The Mac's heat the last step warmed toward.
    private(set) var heatTarget: CGFloat = 0
    /// How fast the snow melts now; eases toward ``DockWinterHeat/meltRate(warmth:)``.
    private(set) var meltRate: CGFloat = 0
    /// How wet and glossy the snow looks, 0 to 1.
    private(set) var wetness: CGFloat = 0
    /// How far warmth has pushed the frost back into the corners, 0 to 1.
    private(set) var thaw: CGFloat = 0
    /// Seconds since the snow last melted.
    private(set) var cooledFor: CGFloat = .infinity
    /// Meltwater on the glass; empty until the snow melts.
    private(set) var water = DockWinterWater()
    private var random = DockWinterRandom(seed: 0xD0CC_51EE7)
    private var seededSnowfall = false

    /// Whether another frame would change nothing visible with the pointer away and no snowfall.
    /// The overlay keeps frames running anyway while the Mac is warm enough to wet the snow.
    var isSettled: Bool {
        guard flakes.isEmpty, puffs.isEmpty, creep >= 1, melts.allSatisfy({ $0.amount <= 0 }), water.isSettled,
              wetness == DockWinterHeat.wetness(warmth: warmth),
              // Below 50 the snow looks the same at any warmth, so it need not finish cooling.
              warmth == heatTarget || max(warmth, heatTarget) < 50 else { return false }
        if meltRate == 0 { return thaw == 0 && drifts.allSatisfy { $0.fill.allSatisfy { $0 >= 1 } } }
        // Still hot, but nothing left to melt: bare glass and no frost.
        return thaw >= 1 && drifts.allSatisfy { $0.fill.allSatisfy { $0 <= 0 } }
    }

    /// Whether the snow is melting this frame.
    var isMelting: Bool { meltRate > 0.05 }

    /// Restarts frost growth, for when winter starts showing.
    mutating func restartCreep(animates: Bool) {
        creep = animates ? 0 : 1
    }

    /// Puts back a full cap and grown frost with dry, cold snow, for the debug settings.
    mutating func freshSnow() {
        for index in drifts.indices { drifts[index].fill = drifts[index].fill.map { _ in 1 } }
        water.clear()
        warmth = 0; heatTarget = 0; meltRate = 0; wetness = 0; thaw = 0; cooledFor = .infinity
    }

    /// Advances by `dt` seconds. Surfaces whose count changed get fresh drifts; ones that only
    /// moved or widened keep theirs.
    mutating func step(_ dt: CGFloat, inputs: DockWinterInputs) {
        let dt = min(max(0, dt), 0.05)
        time += Double(dt)
        if drifts.count != inputs.surfaces.count {
            drifts = inputs.surfaces.indices.map { DockWinterDrift(seed: 0x5A0_0000 &+ UInt64($0) &* 977) }
            melts = Array(repeating: Melt(), count: inputs.surfaces.count)
        }
        guard inputs.animates else {
            // Reduce Motion and Low Power: a still scene, fully grown.
            for index in drifts.indices { drifts[index].fill = drifts[index].fill.map { _ in 1 } }
            melts = melts.map { _ in Melt() }
            flakes.removeAll(); puffs.removeAll(); creep = 1
            // No melting either: dry, cold snow.
            water.clear()
            warmth = 0; heatTarget = 0; meltRate = 0; wetness = 0; thaw = 0; cooledFor = .infinity
            return
        }
        creep = min(1, creep + dt / CGFloat(DockWinterStyle.frostCreepDuration))
        stepMelt(dt, inputs: inputs)
        stepHeat(dt, inputs: inputs)
        if inputs.holdsSnow {
            if let tap = inputs.tap { knock(at: tap, inputs: inputs) }
            stepDrifts(dt, inputs: inputs)
            water.step(dt, inputs: DockWinterWater.Inputs(
                surfaces: inputs.surfaces, cornerRadius: inputs.cornerRadius, icons: inputs.icons,
                canvasHeight: inputs.canvasSize.height, melt: meltRate,
                freezing: !isMelting && cooledFor > DockWinterHeat.refreezeDelay, timeScale: inputs.timeScale),
                drifts: &drifts)
            stepFlakes(dt, inputs: inputs)
        } else {
            // An edge without snow never steps the drifts, so a cap knocked off before the dock
            // moved there is filled at once; otherwise the scene could never settle.
            flakes.removeAll()
            water.clear()
            for index in drifts.indices where drifts[index].fill.contains(where: { $0 < 1 }) {
                drifts[index].fill = drifts[index].fill.map { max($0, 1) }
            }
        }
        stepPuffs(dt)
    }

    // MARK: Heat

    /// Warms or cools the snow toward the Mac's heat and derives the melt rate, wetness, and how
    /// far the frost has thawed. Rates run on `timeScale`; the melt rate itself eases in real time
    /// so drops start and stop smoothly.
    private mutating func stepHeat(_ dt: CGFloat, inputs: DockWinterInputs) {
        let scaled = dt * inputs.timeScale
        let lag = inputs.heat > warmth ? DockWinterHeat.warmUp : DockWinterHeat.coolDown
        heatTarget = inputs.heat
        warmth += (inputs.heat - warmth) * min(1, scaled / lag)
        if abs(inputs.heat - warmth) < 0.5 { warmth = inputs.heat }
        let goal = DockWinterHeat.meltRate(warmth: warmth)
        meltRate += (goal - meltRate) * min(1, dt / 1.5)
        if goal == 0, meltRate < 0.02 { meltRate = 0 }
        let wet = DockWinterHeat.wetness(warmth: warmth)
        wetness += (wet - wetness) * min(1, scaled / (wet > wetness ? 2.5 : 12))
        if abs(wet - wetness) < 0.005 { wetness = wet }
        cooledFor = isMelting ? 0 : cooledFor + dt
        if isMelting {
            thaw = min(1, thaw + scaled * meltRate * DockWinterHeat.frostThaw)
        } else if cooledFor > DockWinterHeat.regrowDelay {
            thaw = max(0, thaw - scaled * DockWinterHeat.frostRegrow)
        }
    }

    // MARK: Frost melt

    private mutating func stepMelt(_ dt: CGFloat, inputs: DockWinterInputs) {
        for (index, surface) in inputs.surfaces.enumerated() where index < melts.count {
            if let pointer = inputs.pointer, surface.contains(pointer) {
                melts[index].center = CGPoint(x: pointer.x - surface.minX, y: pointer.y - surface.minY)
                melts[index].amount = min(0.9, melts[index].amount + dt * 1.2)
            } else if melts[index].amount > 0 {
                melts[index].amount = max(0, melts[index].amount - dt * 0.45)
            }
        }
    }

    // MARK: Snow cap

    /// Clears the drift above the icon under `tap`, or a short stretch around it between icons,
    /// in one burst. The cleared snow then builds back at the usual rate.
    private mutating func knock(at tap: CGPoint, inputs: DockWinterInputs) {
        guard let index = inputs.surfaces.indices.first(where: {
            $0 < drifts.count && inputs.surfaces[$0].minX <= tap.x && tap.x <= inputs.surfaces[$0].maxX
        }) else { return }
        let surface = inputs.surfaces[index]
        let span = inputs.icons.first { $0.minX <= tap.x && tap.x <= $0.maxX }.map { ($0.minX, $0.maxX) }
            ?? (tap.x - 16, tap.x + 16)
        let x0 = max(0, span.0 - surface.minX + 2), x1 = min(surface.width, span.1 - surface.minX - 2)
        guard x1 > x0 else { return }
        var drift = drifts[index]
        let columnWidth = surface.width / CGFloat(drift.fill.count)
        let middle = (x0 + x1) / 2
        if drift.height(middle, width: surface.width, radius: inputs.cornerRadius) > 0.5 { knockCount += 1 }
        let first = drift.bin(x0, width: surface.width), last = drift.bin(x1, width: surface.width)
        // The snow just outside the cleared span slumps into it, so the break has sloped sides
        // instead of a straight wall.
        let slump = 4
        for offset in 1...slump {
            let keep = CGFloat(offset) / CGFloat(slump + 1)
            for bin in [first - offset, last + offset] where drift.fill.indices.contains(bin) {
                drift.fill[bin] = min(drift.fill[bin], keep)
            }
        }
        for bin in first...last {
            let x = (CGFloat(bin) + 0.5) * columnWidth
            let height = drift.height(x, width: surface.width, radius: inputs.cornerRadius)
            drift.fill[bin] = 0
            // About one puff per two square points of snow, like the hover knock-off's burst.
            guard height > 0, random.unit() < height * columnWidth * 0.5 else { continue }
            let top = DockWinterDrift.edgeY(x, width: surface.width, radius: inputs.cornerRadius) - height * 0.5
            puffs.append(Puff(x: surface.minX + x, y: surface.minY + top,
                              vx: (x - middle) * 3 + (random.unit() - 0.5) * 60,
                              vy: -50 - random.unit() * 90, radius: 0.7 + random.unit() * 1.5,
                              age: 0, life: 0.6 + random.unit() * 0.7))
        }
        drifts[index] = drift
    }

    /// Icons that rise to within 2 points of the rim clear the snow above them in a burst of
    /// puffs; elsewhere the drift builds back up at a rate tied to the snowfall.
    private mutating func stepDrifts(_ dt: CGFloat, inputs: DockWinterInputs) {
        let depth = DockWinterStyle.capDepth
        // Wet snow from a melt builds back slower, so the melt stays visible for a while.
        let regrow = 0.6 * (0.3 + (inputs.snowfall ? DockWinterStyle.snowfall : 0)) * dt / max(1, depth)
            * (wetness > 0.05 ? 0.25 : 1)
        for (index, surface) in inputs.surfaces.enumerated() where index < drifts.count && surface.width > 0 {
            var drift = drifts[index]
            var hit = Array(repeating: false, count: drift.fill.count)
            for icon in inputs.icons where icon.maxX > surface.minX && icon.minX < surface.maxX {
                let push = surface.minY - icon.minY + 2
                guard push > 0 else { continue }
                let x0 = icon.minX - surface.minX + 3, x1 = icon.maxX - surface.minX - 3
                guard x1 > x0 else { continue }
                let rate = min(5, push / 4) * dt * 1.6
                let first = drift.bin(x0, width: surface.width), last = drift.bin(x1, width: surface.width)
                let columnWidth = surface.width / CGFloat(drift.fill.count)
                for bin in first...last {
                    hit[bin] = true
                    let before = drift.fill[bin]
                    drift.fill[bin] = max(0, before - rate)
                    let lost = (before - drift.fill[bin]) * depth * columnWidth
                    guard lost > 0, random.unit() < lost * 1.4 else { continue }
                    let x = (CGFloat(bin) + 0.5) * columnWidth
                    let top = DockWinterDrift.edgeY(x, width: surface.width, radius: inputs.cornerRadius)
                        - drift.height(x, width: surface.width, radius: inputs.cornerRadius) * 0.6
                    puffs.append(Puff(x: surface.minX + x, y: surface.minY + top,
                                      vx: (x - (x0 + x1) / 2) * 2.2 + (random.unit() - 0.5) * 50,
                                      vy: -30 - random.unit() * 70, radius: 0.7 + random.unit() * 1.4,
                                      age: 0, life: 0.6 + random.unit() * 0.6))
                }
            }
            if isMelting {
                // Each column melts at its own pace, so the cap thins unevenly instead of sinking flat.
                let loss = dt * inputs.timeScale * meltRate / DockWinterHeat.capMeltTime
                for bin in drift.fill.indices where drift.fill[bin] > 0 {
                    drift.fill[bin] = max(0, drift.fill[bin] - loss * Self.grain(bin))
                }
            } else if cooledFor > DockWinterHeat.regrowDelay {
                for bin in drift.fill.indices where !hit[bin] && drift.fill[bin] < 1 {
                    drift.fill[bin] = min(1, drift.fill[bin] + regrow)
                }
            }
            drifts[index] = drift
        }
        if puffs.count > 240 { puffs.removeFirst(puffs.count - 240) }
    }

    /// A fixed melt pace per column, 0.6 to 1.4.
    private static func grain(_ bin: Int) -> CGFloat {
        let value = sin(CGFloat(bin) * 12.9898) * 43758.5453
        return 0.6 + 0.8 * (value - value.rounded(.down))
    }

    // MARK: Snowfall

    private mutating func stepFlakes(_ dt: CGFloat, inputs: DockWinterInputs) {
        guard inputs.snowfall, let top = inputs.surfaces.map(\.minY).min(), top > 8 else {
            flakes.removeAll(); seededSnowfall = false
            return
        }
        let bandTop = max(0, top - DockWinterStyle.snowfallBand)
        let area = inputs.canvasSize.width * (top - bandTop)
        let target = Int((area * DockWinterStyle.flakeDensity * DockWinterStyle.snowfall).rounded())
        // The first frame scatters flakes through the band so snow does not start as one front.
        while flakes.count < target { flakes.append(spawn(bandTop: bandTop, top: top, width: inputs.canvasSize.width,
                                                           anywhere: !seededSnowfall)) }
        seededSnowfall = true
        if flakes.count > target { flakes.removeLast(flakes.count - target) }
        for index in flakes.indices.reversed() {
            flakes[index].y += flakes[index].speed * dt
            let flake = flakes[index]
            let x = flake.x + sin(CGFloat(time) * flake.sway + flake.phase) * flake.amplitude
            if land(x: x, y: flake.y, radius: flake.radius, inputs: inputs) || flake.y > inputs.canvasSize.height + 6 {
                flakes[index] = spawn(bandTop: bandTop, top: top, width: inputs.canvasSize.width, anywhere: false)
            }
        }
    }

    /// Whether a flake at (`x`, `y`) has reached a drift, adding to it if so.
    private mutating func land(x: CGFloat, y: CGFloat, radius: CGFloat, inputs: DockWinterInputs) -> Bool {
        for (index, surface) in inputs.surfaces.enumerated() where index < drifts.count {
            let local = x - surface.minX
            guard local >= 0, local <= surface.width, y < surface.maxY else { continue }
            let rest = surface.minY + DockWinterDrift.edgeY(local, width: surface.width, radius: inputs.cornerRadius)
                - drifts[index].height(local, width: surface.width, radius: inputs.cornerRadius)
            guard y >= rest else { return false }
            // Flakes melt on warm snow instead of piling up.
            guard meltRate <= 0.3 else { return true }
            let bin = drifts[index].bin(local, width: surface.width)
            for offset in -3...3 {
                let column = bin + offset
                guard drifts[index].fill.indices.contains(column) else { continue }
                let add = 0.25 * radius / DockWinterStyle.capDepth * (1 - CGFloat(abs(offset)) / 4)
                drifts[index].fill[column] = min(DockWinterDrift.maxFill, drifts[index].fill[column] + add)
            }
            return true
        }
        return false
    }

    private mutating func spawn(bandTop: CGFloat, top: CGFloat, width: CGFloat, anywhere: Bool) -> Flake {
        let radius = 0.6 + random.unit() * random.unit() * 1.6
        let y = anywhere ? bandTop + random.unit() * (top - bandTop) : bandTop - 6 - random.unit() * 30
        return Flake(x: random.unit() * width, y: y, radius: radius, speed: 18 + radius * 18 + random.unit() * 8,
                     phase: random.unit() * 6.28, sway: 0.6 + random.unit() * 1.2, amplitude: 4 + random.unit() * 8,
                     alpha: 0.55 + random.unit() * 0.45, top: bandTop,
                     // The panel's headroom often cuts the band short of its full height. Flakes
                     // still start invisible at its top, so they never appear at a hard edge,
                     // and the fade shrinks with the band so they reach full strength before
                     // the dock.
                     fade: max(1, min(DockWinterStyle.snowfallFadeIn, (top - bandTop) * 0.6)))
    }

    /// Opacity of a flake after its fade-in below the band's top.
    static func fadeIn(_ flake: Flake) -> CGFloat {
        flake.alpha * min(1, max(0, (flake.y - flake.top) / flake.fade))
    }

    /// A flake's drawn horizontal position, including its sway.
    func swayedX(_ flake: Flake) -> CGFloat {
        flake.x + sin(CGFloat(time) * flake.sway + flake.phase) * flake.amplitude
    }

    // MARK: Puffs

    private mutating func stepPuffs(_ dt: CGFloat) {
        for index in puffs.indices.reversed() {
            puffs[index].age += dt
            if puffs[index].age > puffs[index].life { puffs.remove(at: index); continue }
            puffs[index].vy += 170 * dt
            puffs[index].vx *= 0.97
            puffs[index].x += puffs[index].vx * dt
            puffs[index].y += puffs[index].vy * dt
        }
    }
}
