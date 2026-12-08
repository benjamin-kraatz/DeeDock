import Combine
import SwiftUI

/// DOKK Holidays on one dock: Advent candles, the Lichterkette, holo glitter, and the midnight
/// fuse. Sits above the icons, so the cable can lift over a magnified one, and covers the whole
/// canvas. Only a bottom dock draws it.
///
/// The view itself never takes clicks. The cable's controller, plug, and outlet publish their
/// regions to ``DockInteraction/holidayHitRects``, and the panel turns presses there into
/// ``DockInteraction/holidayGrab``.
///
/// This view holds only what changes rarely: the day and Low Power Mode. The frames are drawn by
/// ``DockHolidayLayerView``, outside the dock's SwiftUI graph, so a flicker or twinkle never
/// updates the rest of the dock.
struct DockHolidayOverlay: View {
    let settings: DockWinterSettings
    let layout: DockGeometry.Layout
    /// Icon sizes the dock is animating toward this pass.
    let sizes: [CGFloat]
    /// One per entry of `sizes`.
    let tiles: [DockHolidayIcon]
    let cornerRadius: CGFloat
    let interaction: DockInteraction
    let reduceMotion: Bool
    /// The glass's idle-fade opacity, which the parts follow.
    var opacity: Double = 1
    /// Seconds over which a change of `opacity` eases in and out; 0 applies it at once.
    var fadeDuration: Double = 0

    /// Low Power Mode, kept current from its notification; see ``DockWinterOverlay``.
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        // Wakes at each local midnight and at the countdown's start, so the day's parts change on their own.
        TimelineView(DockHolidaySchedule()) { day in
            if layout.edge == .bottom, DockHolidayCalendar.effects(on: day.date).drawsOnDock {
                DockHolidayLayer(settings: settings, layout: layout, sizes: sizes, tiles: tiles, cornerRadius: cornerRadius,
                                 interaction: interaction, animates: !reduceMotion && !lowPower, opacity: opacity,
                                 fadeDuration: fadeDuration, day: day.date)
                    .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
                    // The last holiday day ended under a running dock: nothing may keep taking clicks.
                    .onDisappear { clearHitRects() }
            }
        }
        .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onDisappear { clearHitRects() }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Drops the parts' click regions and has the panel route the pointer again at once, so a
    /// pointer resting where the outlet was does not keep its next click from reaching the window below.
    private func clearHitRects() {
        guard !interaction.holidayHitRects.isEmpty else { return }
        interaction.holidayHitRects = []
        interaction.geometryDidChange?()
    }
}

/// Hosts one dock's ``DockHolidayLayerView`` in the dock's canvas and hands it the dock's inputs.
///
/// SwiftUI calls `updateNSView` only when the dock's graph re-renders, such as on magnification or
/// a settings change, never for a frame of flicker. The idle fade runs on the view's layer with
/// the same ease-in-out curve and duration as the glass's.
private struct DockHolidayLayer: NSViewRepresentable {
    let settings: DockWinterSettings
    let layout: DockGeometry.Layout
    let sizes: [CGFloat]
    let tiles: [DockHolidayIcon]
    let cornerRadius: CGFloat
    let interaction: DockInteraction
    let animates: Bool
    let opacity: Double
    let fadeDuration: Double
    /// The schedule entry's date. It differs at each entry, so SwiftUI calls `updateNSView` and a
    /// paused scene takes up the new day's parts, such as the glitter from 30 December.
    let day: Date

    func makeNSView(context: Context) -> DockHolidayLayerView {
        let view = DockHolidayLayerView(configuration: configuration(in: context), interaction: interaction)
        view.alphaValue = opacity
        return view
    }

    func updateNSView(_ view: DockHolidayLayerView, context: Context) {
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

    static func dismantleNSView(_ view: DockHolidayLayerView, coordinator: ()) {
        view.tearDown()
    }

    private func configuration(in context: Context) -> DockHolidayLayerView.Configuration {
        DockHolidayLayerView.Configuration(settings: settings, layout: layout, sizes: sizes, tiles: tiles,
                                           cornerRadius: cornerRadius, animates: animates,
                                           dark: context.environment.colorScheme == .dark)
    }
}

/// Timeline entries at each moment the holiday effects can change: now, then every local midnight
/// and the countdown's start, as ``DockHolidayCalendar/nextChange(after:calendar:)`` finds them.
struct DockHolidaySchedule: TimelineSchedule {
    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        AnySequence(sequence(first: startDate) { DockHolidayCalendar.nextChange(after: $0) })
    }
}

#if DEBUG
/// Holiday previews on classic glass, at the dock's default size. The preview date decides what
/// shows; Xcode previews run on today's date, so outside the season the dock shows bare glass.
private struct DockHolidayOverlayPreview: View {
    let reduceMotion: Bool

    var body: some View {
        let interaction = DockInteraction()
        let layout = DockGeometry.layout(count: 7, favoriteCount: 5, availableLength: 640)
        let sizes = Array(repeating: layout.iconSize, count: 7)
        let surface = layout.surfaceFrame(sizes: sizes)
        let tints: [DockHolidayTint] = [.rgb(0.3, 0.6, 1), .rainbow, .rgb(1, 0.35, 0.35), .gold,
                                        .rgb(0.35, 0.85, 0.5), .rgb(0.8, 0.45, 1), .gold]
        ZStack(alignment: .topLeading) {
            DockBackgroundView(reduceTransparency: false)
                .frame(width: surface.width, height: surface.height)
                .position(x: surface.midX, y: surface.midY)
            DockHolidayOverlay(settings: DockWinterSettings(mode: .always), layout: layout, sizes: sizes,
                               tiles: tints.enumerated().map { DockHolidayIcon(id: "app:preview.\($0.offset)", tint: $0.element) },
                               cornerRadius: 22, interaction: interaction, reduceMotion: reduceMotion)
        }
        .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
        .background(LinearGradient(colors: [Color(red: 0.03, green: 0.05, blue: 0.12), Color(red: 0.13, green: 0.2, blue: 0.38)],
                                   startPoint: .top, endPoint: .bottom))
    }
}

#Preview("Holidays, today") {
    DockHolidayOverlayPreview(reduceMotion: false)
        .preferredColorScheme(.dark)
}

#Preview("Holidays, Reduce Motion stand-in") {
    // `reduceMotion: true` stands in for the system setting: one still frame.
    DockHolidayOverlayPreview(reduceMotion: true)
        .preferredColorScheme(.light)
}
#endif
