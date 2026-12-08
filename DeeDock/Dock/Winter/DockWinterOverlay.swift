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
///
/// This view holds only what changes rarely: the season, Low Power Mode, and the heat monitor's
/// demand. The frames are drawn by ``DockWinterLayerView``, outside the dock's SwiftUI graph, so
/// a frame of snow never updates the rest of the dock.
struct DockWinterOverlay: View {
    let settings: DockWinterSettings
    let layout: DockGeometry.Layout
    /// Icon sizes the dock is animating toward this pass.
    let sizes: [CGFloat]
    let cornerRadius: CGFloat
    let interaction: DockInteraction
    let reduceMotion: Bool
    /// The glass's idle-fade opacity, which the snow follows.
    var opacity: Double = 1
    /// Seconds over which a change of `opacity` eases in and out; 0 applies it at once.
    var fadeDuration: Double = 0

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
        return DockWinterLayer(settings: settings, layout: layout, sizes: sizes, cornerRadius: cornerRadius,
                               interaction: interaction, animates: animates, opacity: opacity, fadeDuration: fadeDuration)
            .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
            // Only a bottom dock melts, and only while its scene animates on screen.
            .task(id: animates && interaction.exposesContent && layout.edge == .bottom) {
                guard animates, interaction.exposesContent, layout.edge == .bottom else { return }
                await heatMonitor.trackLoad()
            }
    }
}

/// Hosts one dock's ``DockWinterLayerView`` in the dock's canvas and hands it the dock's inputs.
///
/// SwiftUI calls `updateNSView` only when the dock's graph re-renders, such as on magnification or
/// a settings change, never for a frame of snow. The idle fade runs on the view's layer with the
/// same ease-in-out curve and duration as the glass's.
private struct DockWinterLayer: NSViewRepresentable {
    let settings: DockWinterSettings
    let layout: DockGeometry.Layout
    let sizes: [CGFloat]
    let cornerRadius: CGFloat
    let interaction: DockInteraction
    let animates: Bool
    let opacity: Double
    let fadeDuration: Double

    func makeNSView(context: Context) -> DockWinterLayerView {
        let view = DockWinterLayerView(configuration: configuration(in: context), interaction: interaction)
        view.alphaValue = opacity
        return view
    }

    func updateNSView(_ view: DockWinterLayerView, context: Context) {
        view.update(configuration(in: context))
        guard view.alphaValue != CGFloat(opacity) else { return }
        if fadeDuration > 0 {
            NSAnimationContext.runAnimationGroup { animation in
                animation.duration = fadeDuration
                animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                view.animator().alphaValue = opacity
            }
        } else {
            view.alphaValue = opacity
        }
    }

    static func dismantleNSView(_ view: DockWinterLayerView, coordinator: ()) {
        view.tearDown()
    }

    private func configuration(in context: Context) -> DockWinterLayerView.Configuration {
        DockWinterLayerView.Configuration(settings: settings, layout: layout, sizes: sizes, cornerRadius: cornerRadius,
                                          animates: animates, dark: context.environment.colorScheme == .dark)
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
