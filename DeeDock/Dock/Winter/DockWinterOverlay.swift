import Combine
import SwiftUI

/// DOKK Winter on one dock: frost on the glass, a snow cap on its top edge, and snow falling
/// into it. Sits between the glass and the icons, covers the whole canvas, and never takes clicks.
///
/// Frames run only while they can change something: while snow falls, the pointer is on the dock,
/// or the scene is still settling. A hidden dock, Reduce Motion, and Low Power Mode draw one
/// still frame with the cap full and the frost grown. Snowfall runs at 30 frames per second and
/// rises to the display rate while the pointer is on the dock, where magnification needs it.
/// A click knocks the snow off the clicked icon, which the pointer's own frames then animate.
///
/// When the Mac runs hot, the snow melts: water runs down the glass between icons and drips off,
/// and it refreezes into icicles once the Mac cools. Frames keep running while the Mac is warm
/// enough to wet the snow, and the CPU load is read only while this scene animates on screen.
struct DockWinterOverlay: View {
    let settings: DockWinterSettings
    let layout: DockGeometry.Layout
    /// Icon sizes the dock is animating toward this pass.
    let sizes: [CGFloat]
    let cornerRadius: CGFloat
    let interaction: DockInteraction
    let reduceMotion: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @State private var simulation = DockWinterSimulation()
    /// Low Power Mode, kept current from its notification. Reading `ProcessInfo` in `body` alone
    /// would miss a change while the dock is idle and nothing else re-evaluates the scene.
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    private let heatMonitor = DockWinterHeatMonitor.shared

    var body: some View {
        // The season is checked hourly, so Seasonal starts and stops on its own without a relaunch.
        TimelineView(.periodic(from: .now, by: 3600)) { season in
            if DockWinterSeason.isActive(settings.mode, on: season.date) {
                scene
            }
        }
        .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var animates: Bool {
        !reduceMotion && !lowPower
    }

    private var scene: some View {
        let animates = self.animates
        // Only a bottom dock holds snow; other edges must not keep frames running for flakes.
        let snowfall = settings.snowfall && animates && layout.edge == .bottom
        let pointerInside = interaction.pointerInside
        let heat = heatMonitor.heat
        let timeScale = heatMonitor.timeScale
        // A settled scene wakes when the heat moves where the snow would look different: wetter
        // from 50, melting from 70. Below 50 it stays paused, so an idle warm Mac costs nothing.
        let heatMoved = layout.edge == .bottom && heat != simulation.steppedHeat && max(heat, simulation.steppedHeat) >= 50
        let paused = !interaction.exposesContent || !animates
            || (!snowfall && !pointerInside && !heatMoved && simulation.isSettled)
        return TimelineView(.animation(minimumInterval: pointerInside ? nil : 1.0 / 30, paused: paused)) { timeline in
            let field = simulation.advance(to: timeline.date, layout: layout, targetSizes: sizes, cornerRadius: cornerRadius,
                                           pointer: canvasPointer, tap: canvasTap, snowfall: snowfall, animates: animates,
                                           heat: layout.edge == .bottom ? heat : 0, timeScale: timeScale,
                                           freshSnow: freshSnowSerial)
            let dark = colorScheme == .dark
            ZStack(alignment: .topLeading) {
                DockWinterFrostLayer(surfaces: simulation.surfaces, restingWidths: simulation.restingSurfaces.map(\.width),
                                     // Warmth shrinks the frost back toward the corners. Stepped,
                                     // so the equatable layer redraws a few times a minute, not every frame.
                                     melts: field.melts, creep: field.creep * (1 - (field.thaw * 40).rounded() / 40),
                                     cornerRadius: cornerRadius, dark: dark,
                                     displayScale: displayScale)
                    .equatable()
                // Only a bottom dock has a top edge for snow to rest on; other edges keep the frost.
                if layout.edge == .bottom {
                    let renderer = DockWinterRenderer(field: field, surfaces: simulation.surfaces, cornerRadius: cornerRadius,
                                                      dark: dark, animates: animates)
                    Canvas { context, _ in renderer.draw(in: &context) }
                }
            }
        }
        .onAppear { simulation.restart(animates: animates) }
        // Only a bottom dock melts, and only while its scene animates on screen.
        .task(id: animates && interaction.exposesContent && layout.edge == .bottom) {
            guard animates, interaction.exposesContent, layout.edge == .bottom else { return }
            await heatMonitor.trackLoad()
        }
    }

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
        return layout.edge.isVertical ? CGPoint(x: point.x, y: point.y - offset) : CGPoint(x: point.x - offset, y: point.y)
    }
}

#if DEBUG
#Preview("Winter on classic glass") {
    let interaction = DockInteraction()
    let settings = DockSettings.defaults
    let layout = DockGeometry.layout(count: 7, favoriteCount: 5, availableLength: 640, settings: settings)
    let surface = layout.surfaceFrame(sizes: Array(repeating: layout.iconSize, count: 7))
    ZStack(alignment: .topLeading) {
        DockBackgroundView(reduceTransparency: false)
            .frame(width: surface.width, height: surface.height)
            .position(x: surface.midX, y: surface.midY)
        DockWinterOverlay(settings: DockWinterSettings(mode: .always), layout: layout,
                          sizes: Array(repeating: layout.iconSize, count: 7), cornerRadius: 22,
                          interaction: interaction, reduceMotion: false)
    }
    .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
    .background(LinearGradient(colors: [Color(red: 0.03, green: 0.05, blue: 0.12), Color(red: 0.13, green: 0.2, blue: 0.38)],
                               startPoint: .top, endPoint: .bottom))
    .preferredColorScheme(.dark)
}

#Preview("Winter, Reduce Motion stand-in") {
    let interaction = DockInteraction()
    let layout = DockGeometry.layout(count: 7, favoriteCount: 5, availableLength: 640)
    let surface = layout.surfaceFrame(sizes: Array(repeating: layout.iconSize, count: 7))
    ZStack(alignment: .topLeading) {
        DockBackgroundView(reduceTransparency: false)
            .frame(width: surface.width, height: surface.height)
            .position(x: surface.midX, y: surface.midY)
        // `reduceMotion: true` stands in for the system setting: a still cap and grown frost.
        DockWinterOverlay(settings: DockWinterSettings(mode: .always), layout: layout,
                          sizes: Array(repeating: layout.iconSize, count: 7), cornerRadius: 22,
                          interaction: interaction, reduceMotion: true)
    }
    .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
    .background(LinearGradient(colors: [Color(red: 0.56, green: 0.70, blue: 0.86), Color(red: 0.95, green: 0.97, blue: 0.98)],
                               startPoint: .top, endPoint: .bottom))
    .preferredColorScheme(.light)
}
#endif
