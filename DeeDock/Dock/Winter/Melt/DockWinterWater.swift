import CoreGraphics

/// Meltwater on one dock: drops that run down the glass between icons, swell at its bottom edge,
/// and fall off; icicles and frozen beads once it cools; slush sliding off the ends and steam
/// rising when it runs very hot. Tuned in `docs/mockups/dokk-melt.html`.
///
/// A plain value stepped by ``DockWinterField``, which owns the drifts the water comes from. Drops
/// on the glass keep the surface and gap they run in rather than a canvas position, so they
/// follow the gap when magnification moves the icons.
nonisolated struct DockWinterWater {
    enum Phase: Equatable {
        /// Running down the glass; may pause and go on, like water on a window.
        case sliding
        /// Swelling at the glass's bottom edge until it is heavy enough to fall.
        case hanging
        /// Off the glass, in canvas coordinates.
        case falling
        /// A bead that froze on the glass.
        case frozen
        /// A hanging drop that froze into an icicle.
        case icicle
        /// Gone; only its wet trail is left to dry.
        case trail
    }

    struct Drop {
        var phase: Phase
        /// The glass surface and the gap between icons the drop runs in. Unused while falling.
        var surface: Int
        var gap: Int
        /// Sideways offset from the gap's center.
        var dx: CGFloat
        /// Depth below the surface's top edge; canvas y while falling.
        var y: CGFloat
        /// Canvas x while falling.
        var x: CGFloat = 0
        var radius: CGFloat
        /// Radius at which a hanging drop lets go.
        var dropAt: CGFloat
        var vx: CGFloat = 0
        var vy: CGFloat = 0
        /// Seconds left before a paused drop runs on.
        var stick: CGFloat
        /// Current icicle length.
        var icicle: CGFloat = 0
        var seed: CGFloat
        /// A clump of slush instead of water.
        var slush = false
        var trail: [TrailPoint] = []
    }

    struct TrailPoint {
        var dx: CGFloat
        var y: CGFloat
        var age: CGFloat
    }

    struct Spark {
        var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, age: CGFloat, life: CGFloat
    }

    struct Wisp {
        var x: CGFloat, y: CGFloat, radius: CGFloat, age: CGFloat, life: CGFloat, phase: CGFloat
    }

    /// One frame's inputs, in canvas coordinates like ``DockWinterInputs``.
    struct Inputs {
        var surfaces: [CGRect]
        var cornerRadius: CGFloat
        var icons: [CGRect]
        var canvasHeight: CGFloat
        /// Melt rate from ``DockWinterHeat/meltRate(warmth:)``; 0 while frozen.
        var melt: CGFloat
        /// Whether the snow has been cool long enough for water to freeze.
        var freezing: Bool
        var timeScale: CGFloat
    }

    /// Wet trails dry within this many seconds.
    static let trailLife: CGFloat = 5
    static let maxDrops = 60

    private(set) var drops: [Drop] = []
    private(set) var sparks: [Spark] = []
    private(set) var wisps: [Wisp] = []
    /// Each surface's gap centers from the last step, canvas x.
    private(set) var gaps: [[CGFloat]] = []
    /// Whether the last step froze the water, so trails stay as frost.
    private(set) var frozen = false
    private var random = DockWinterRandom(seed: 0x3A7E_D209)

    /// Whether another frame would change nothing: only frozen water and grown icicles are left.
    var isSettled: Bool {
        sparks.isEmpty && wisps.isEmpty && drops.allSatisfy {
            switch $0.phase {
            case .frozen: true
            case .icicle: $0.icicle >= Self.icicleLength($0.radius)
            case .trail: frozen
            default: false
            }
        }
    }

    /// The canvas position of a drop on the glass, or nil when its gap is gone.
    func position(of drop: Drop, surfaces: [CGRect]) -> CGPoint? {
        if drop.phase == .falling { return CGPoint(x: drop.x, y: drop.y) }
        guard surfaces.indices.contains(drop.surface), gaps.indices.contains(drop.surface),
              gaps[drop.surface].indices.contains(drop.gap) else { return nil }
        return CGPoint(x: gaps[drop.surface][drop.gap] + drop.dx, y: surfaces[drop.surface].minY + drop.y)
    }

    /// Full length of an icicle frozen from a drop of `radius`; short enough to fit the margin
    /// under the glass.
    static func icicleLength(_ radius: CGFloat) -> CGFloat {
        min(7, 2.5 + radius * 1.8)
    }

    /// Gap centers on `surface`: the padding at each end and the space between neighboring icons.
    static func gaps(in surface: CGRect, icons: [CGRect]) -> [CGFloat] {
        let inside = icons.filter { $0.midX > surface.minX && $0.midX < surface.maxX }.sorted { $0.minX < $1.minX }
        guard let first = inside.first, let last = inside.last else { return [] }
        var centers = [(surface.minX + first.minX) / 2]
        for (left, right) in zip(inside, inside.dropFirst()) where right.minX - left.maxX > 2 {
            centers.append((left.maxX + right.minX) / 2)
        }
        centers.append((last.maxX + surface.maxX) / 2)
        return centers
    }

    /// Removes every drop, for fresh snow or a still scene.
    mutating func clear() {
        drops.removeAll(); sparks.removeAll(); wisps.removeAll()
    }

    /// Advances by `dt` seconds, taking snow from `drifts` for new water and slush.
    mutating func step(_ dt: CGFloat, inputs: Inputs, drifts: inout [DockWinterDrift]) {
        let previous = gaps
        gaps = inputs.surfaces.map { Self.gaps(in: $0, icons: inputs.icons) }
        // A tile added or removed renumbers the gaps; water there would jump to another gap, so
        // the surface's water on the glass goes instead.
        if previous.count != gaps.count {
            drops.removeAll { $0.phase != .falling }
        } else {
            let changed = Set(gaps.indices.filter { gaps[$0].count != previous[$0].count })
            if !changed.isEmpty { drops.removeAll { $0.phase != .falling && changed.contains($0.surface) } }
        }
        frozen = inputs.freezing
        let melt = inputs.melt, melting = melt > 0.05
        // Demo speed shortens the melt more than it multiplies drops, so the glass does not flood.
        let pace = inputs.timeScale.squareRoot()
        if melting, drops.count < Self.maxDrops, random.unit() < dt * 0.35 * melt * pace {
            spawn(inputs: inputs, drifts: &drifts)
        }
        if melt > 1.5, random.unit() < dt * 0.35 * (melt - 1.5) * pace {
            shedSlush(inputs: inputs, drifts: &drifts)
        }
        if melt > 1.9, wisps.count < 30, random.unit() < dt * 2 * melt {
            steam(inputs: inputs, drifts: drifts)
        }
        stepDrops(dt, inputs: inputs)
        stepSparks(dt)
    }

    // MARK: New water

    private mutating func spawn(inputs: Inputs, drifts: inout [DockWinterDrift]) {
        guard !inputs.surfaces.isEmpty else { return }
        for _ in 0..<6 {
            let surfaceIndex = Int(random.unit() * CGFloat(inputs.surfaces.count))
            guard surfaceIndex < drifts.count, !gaps[surfaceIndex].isEmpty else { continue }
            let surface = inputs.surfaces[surfaceIndex]
            let gap = Int(random.unit() * CGFloat(gaps[surfaceIndex].count))
            let local = gaps[surfaceIndex][gap] - surface.minX
            // Water comes out of the snow above the gap, so bare glass stays dry.
            guard drifts[surfaceIndex].height(local, width: surface.width, radius: inputs.cornerRadius) >= 1.2 else { continue }
            let bin = drifts[surfaceIndex].bin(local, width: surface.width)
            for column in (bin - 2)...(bin + 2) where drifts[surfaceIndex].fill.indices.contains(column) {
                drifts[surfaceIndex].fill[column] = max(0, drifts[surfaceIndex].fill[column] - 0.04)
            }
            let melt = inputs.melt
            // Hotter runs bigger beads that let go sooner, and at the top end a run of them per gap.
            let run = melt > 1.6 ? 1 + Int(random.unit() * melt) : 1
            let top = DockWinterDrift.edgeY(local, width: surface.width, radius: inputs.cornerRadius) + 1.5
            for index in 0..<run {
                let radius = 1.1 + random.unit() * 0.6 + 0.25 * melt
                drops.append(Drop(phase: .sliding, surface: surfaceIndex, gap: gap, dx: (random.unit() - 0.5) * 1.6,
                                  y: top, radius: radius,
                                  dropAt: max(radius + 0.4, 2.7 + random.unit() * 0.5 - 0.2 * melt),
                                  stick: random.unit() * 0.6 + CGFloat(index) * 0.35, seed: random.unit() * 10))
            }
            return
        }
    }

    /// Breaks a clump of wet slush off one end of a drift and drops it past the glass.
    private mutating func shedSlush(inputs: Inputs, drifts: inout [DockWinterDrift]) {
        guard !inputs.surfaces.isEmpty else { return }
        let surfaceIndex = Int(random.unit() * CGFloat(inputs.surfaces.count))
        guard surfaceIndex < drifts.count else { return }
        let surface = inputs.surfaces[surfaceIndex]
        let left = random.unit() < 0.5
        let inset = 8 + random.unit() * 8
        let local = left ? inset : surface.width - inset
        let height = drifts[surfaceIndex].height(local, width: surface.width, radius: inputs.cornerRadius)
        guard height >= 2.5 else { return }
        let bin = drifts[surfaceIndex].bin(local, width: surface.width)
        for column in (bin - 3)...(bin + 3) where drifts[surfaceIndex].fill.indices.contains(column) {
            drifts[surfaceIndex].fill[column] *= 0.35
        }
        let top = DockWinterDrift.edgeY(local, width: surface.width, radius: inputs.cornerRadius)
        drops.append(Drop(phase: .falling, surface: surfaceIndex, gap: 0, dx: 0, y: surface.minY + top - height / 2,
                          x: surface.minX + local, radius: 2.4 + random.unit() * 0.8, dropAt: 0,
                          vx: (left ? -1 : 1) * (40 + random.unit() * 15), stick: 0, seed: 0, slush: true))
    }

    private mutating func steam(inputs: Inputs, drifts: [DockWinterDrift]) {
        guard !inputs.surfaces.isEmpty else { return }
        let surfaceIndex = Int(random.unit() * CGFloat(inputs.surfaces.count))
        guard surfaceIndex < drifts.count else { return }
        let surface = inputs.surfaces[surfaceIndex]
        let span = max(1, surface.width - 2 * inputs.cornerRadius)
        let local = inputs.cornerRadius + random.unit() * span
        let height = drifts[surfaceIndex].height(local, width: surface.width, radius: inputs.cornerRadius)
        // Steam rises from the snow; bare glass gives none, so a melted-out dock can settle.
        guard height > 1.5 else { return }
        let top = DockWinterDrift.edgeY(local, width: surface.width, radius: inputs.cornerRadius) - height
        wisps.append(Wisp(x: surface.minX + local, y: surface.minY + top, radius: 3 + random.unit() * 2,
                          age: 0, life: 1.8 + random.unit(), phase: random.unit() * 6.28))
    }

    // MARK: Motion

    private mutating func stepDrops(_ dt: CGFloat, inputs: Inputs) {
        let melt = inputs.melt, melting = melt > 0.05
        var fallen: [Drop] = []
        for index in drops.indices {
            var drop = drops[index]
            if drop.phase != .falling {
                guard inputs.surfaces.indices.contains(drop.surface), gaps.indices.contains(drop.surface),
                      gaps[drop.surface].indices.contains(drop.gap) else { drops[index].phase = .trail; drops[index].trail = []; continue }
            }
            // Warmth thaws frozen water back into drops; a long enough chill freezes it again.
            if melting, drop.phase == .frozen { drop.phase = .sliding }
            if melting, drop.phase == .icicle { drop.phase = .hanging }
            if inputs.freezing, drop.phase == .sliding { drop.phase = .frozen }
            if inputs.freezing, drop.phase == .hanging { drop.phase = .icicle }

            switch drop.phase {
            case .sliding:
                guard melting else { break }
                if drop.stick > 0 { drop.stick -= dt; break }
                drop.y += (14 + drop.radius * 6) * (0.5 + melt * 0.35) * dt
                drop.dx += sin(drop.y * 0.15 + drop.seed) * 0.05
                if random.unit() < dt * 0.7 { drop.stick = 0.2 + random.unit() * 0.7 }
                if drop.trail.last.map({ drop.y - $0.y > 2 }) ?? true, drop.trail.count < 40 {
                    drop.trail.append(TrailPoint(dx: drop.dx, y: drop.y, age: 0))
                }
                let bottom = bottomDepth(of: drop, inputs: inputs)
                if drop.y >= bottom - drop.radius * 0.4 {
                    if let host = drops.indices.first(where: { $0 != index && drops[$0].phase == .hanging
                        && drops[$0].surface == drop.surface && drops[$0].gap == drop.gap
                        && abs(drops[$0].dx - drop.dx) < 4 }) {
                        drops[host].radius = (drops[host].radius * drops[host].radius + drop.radius * drop.radius).squareRoot()
                        drop.phase = .trail
                    } else {
                        drop.phase = .hanging
                        drop.y = bottom
                    }
                }
            case .hanging:
                drop.y = bottomDepth(of: drop, inputs: inputs)
                if melting { drop.radius += dt * 0.12 * melt }
                if drop.icicle > 0 { drop.icicle = max(0, drop.icicle - dt * 6) }
                if drop.radius > drop.dropAt, let point = position(of: drop, surfaces: inputs.surfaces) {
                    fallen.append(Drop(phase: .falling, surface: drop.surface, gap: drop.gap, dx: 0,
                                       y: point.y + drop.radius, x: point.x, radius: drop.radius, dropAt: 0,
                                       stick: 0, seed: drop.seed))
                    drop.phase = .trail
                }
            case .icicle:
                drop.y = bottomDepth(of: drop, inputs: inputs)
                drop.icicle = min(Self.icicleLength(drop.radius), drop.icicle + dt * 4)
            case .falling:
                drop.vy += 1100 * dt
                drop.x += drop.vx * dt
                drop.y += drop.vy * dt
                if drop.y >= inputs.canvasHeight - 1 {
                    for _ in 0..<(drop.slush ? 3 : 4) {
                        sparks.append(Spark(x: drop.x, y: inputs.canvasHeight - 1.5, vx: (random.unit() - 0.5) * 140,
                                            vy: -50 - random.unit() * 80, age: 0, life: 0.25 + random.unit() * 0.2))
                    }
                    drop.phase = .trail
                    drop.trail = []
                }
            case .frozen, .trail:
                break
            }
            // Trails dry unless the water froze; frozen ones stay as frost lines.
            let dries = !(drop.phase == .frozen || drop.phase == .icicle || (drop.phase == .trail && inputs.freezing))
            if dries {
                for point in drop.trail.indices { drop.trail[point].age += dt }
                drop.trail.removeAll { $0.age >= Self.trailLife }
            }
            drops[index] = drop
        }
        drops.removeAll { $0.phase == .trail && $0.trail.isEmpty }
        drops.append(contentsOf: fallen)
    }

    /// Depth of the glass's bottom edge below its top edge under `drop`, following the rounded ends.
    private func bottomDepth(of drop: Drop, inputs: Inputs) -> CGFloat {
        let surface = inputs.surfaces[drop.surface]
        let local = gaps[drop.surface][drop.gap] + drop.dx - surface.minX
        return surface.height - DockWinterDrift.edgeY(local, width: surface.width, radius: inputs.cornerRadius)
    }

    private mutating func stepSparks(_ dt: CGFloat) {
        for index in sparks.indices {
            sparks[index].age += dt
            sparks[index].vy += 900 * dt
            sparks[index].x += sparks[index].vx * dt
            sparks[index].y += sparks[index].vy * dt
        }
        sparks.removeAll { $0.age >= $0.life }
        for index in wisps.indices {
            wisps[index].age += dt
            wisps[index].y -= 15 * dt
            wisps[index].radius += 4 * dt
            wisps[index].x += sin(wisps[index].age * 2 + wisps[index].phase) * 0.2
        }
        wisps.removeAll { $0.age >= $0.life }
    }
}
