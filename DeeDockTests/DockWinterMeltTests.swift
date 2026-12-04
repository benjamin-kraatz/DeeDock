import CoreGraphics
import Foundation
import Testing
@testable import DeeDock

struct DockWinterMeltTests {
    @Test("A hot Mac melts the cap into water, and the water freezes once it cools")
    func meltsAndRefreezes() {
        #expect(DockWinterHeat.heat(thermal: .nominal, cpuLoad: 85) == 85)
        #expect(DockWinterHeat.heat(thermal: .serious, cpuLoad: 0) == 78)
        #expect(DockWinterHeat.meltRate(warmth: 69) == 0)
        #expect(DockWinterHeat.meltRate(warmth: 95) > DockWinterHeat.meltRate(warmth: 80))

        let surface = CGRect(x: 20, y: 90, width: 400, height: 64)
        let icons = (0..<6).map { CGRect(x: 34 + CGFloat($0) * 64, y: 98, width: 48, height: 48) }
        var field = DockWinterField()
        func run(heat: CGFloat, seconds: Int) {
            for _ in 0..<(seconds * 20) {
                field.step(0.05, inputs: DockWinterInputs(surfaces: [surface], cornerRadius: 20, icons: icons, pointer: nil,
                                                          holdsSnow: true, snowfall: false, animates: true,
                                                          canvasSize: CGSize(width: 440, height: 162), heat: heat, timeScale: 10))
            }
        }
        // A short spike does not melt anything; the snow has to warm up first.
        run(heat: 95, seconds: 1)
        #expect(field.meltRate == 0)

        run(heat: 95, seconds: 12)
        let fill = field.drifts[0].fill
        #expect(fill.reduce(0, +) / CGFloat(fill.count) < 0.7)
        #expect(!field.water.drops.isEmpty)

        run(heat: 10, seconds: 30)
        #expect(field.meltRate == 0)
        #expect(field.water.drops.allSatisfy { [.frozen, .icicle, .trail].contains($0.phase) })
        #expect(field.water.drops.contains { $0.phase == .icicle || $0.phase == .frozen })
    }
}
