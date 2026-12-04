import Combine
import SwiftUI

/// DOKK Holidays on one dock: Advent candles, the Nikolaus hat, the Lichterkette, holo glitter,
/// and the midnight fuse. Sits above the icons, so the cable can lift over a magnified one, and
/// covers the whole canvas. Only a bottom dock draws it.
///
/// The view itself never takes clicks. The hat and the cable's controller, plug, and outlet
/// publish their regions to ``DockInteraction/holidayHitRects``, and the panel turns presses there
/// into ``DockInteraction/holidayGrab``.
///
/// Frames run at 30 per second while something flickers or twinkles, at the display rate while
/// the pointer is on the dock or the plug is held, and not at all once a hat-only scene settles.
/// A hidden dock, Reduce Motion, and Low Power Mode draw one still frame.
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

    @Environment(\.colorScheme) private var colorScheme
    @State private var simulation = DockHolidaySimulation()
    /// Low Power Mode, kept current from its notification; see ``DockWinterOverlay``.
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        // Wakes at each local midnight and at the countdown's start, so the day's parts change on their own.
        TimelineView(DockHolidaySchedule()) { day in
            if layout.edge == .bottom, DockHolidayCalendar.effects(on: day.date).drawsOnDock {
                scene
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

    private var scene: some View {
        let animates = !reduceMotion && !lowPower
        let effects = DockHolidayCalendar.effects(on: .now)
        // Flames, bulbs, glints, and the fuse change every frame on their own; a lone hat rests.
        let continuous = effects.candles > 0 || (effects.lights && simulation.lightsPowered) || effects.glitter
            || countdownProgress(at: .now) != nil
        let fast = interaction.pointerInside || simulation.isDragging
        let paused = !interaction.exposesContent || (!animates && !simulation.isDragging)
            || (!continuous && !fast && simulation.isSettled)
        return TimelineView(.animation(minimumInterval: fast ? nil : 1.0 / 30, paused: paused)) { timeline in
            let effects = DockHolidayCalendar.effects(on: timeline.date)
            let frame = simulation.advance(to: timeline.date, effects: effects, countdown: countdownProgress(at: timeline.date),
                                           layout: layout, targetSizes: sizes, tiles: tiles, cornerRadius: cornerRadius,
                                           interaction: interaction, snowCap: snowCap(on: timeline.date),
                                           animates: animates, dark: colorScheme == .dark)
            let renderer = simulation.renderer(effects: effects, pattern: settings.lightPattern, frame: frame)
            Canvas { context, _ in
                var context = context
                renderer.draw(in: &context)
            }
        }
    }

    /// Drops the parts' click regions and has the panel route the pointer again at once, so a
    /// pointer resting where the outlet was does not keep its next click from reaching the window below.
    private func clearHitRects() {
        guard !interaction.holidayHitRects.isEmpty else { return }
        interaction.holidayHitRects = []
        interaction.geometryDidChange?()
    }

    /// Whether the winter cap is on the glass today, so parts rest on the snow.
    private func snowCap(on date: Date) -> Bool {
        DockWinterSeason.isActive(settings.mode, on: date)
    }

    /// 0 to 1 through the countdown's ten seconds on 31 December, nil outside them.
    private func countdownProgress(at date: Date) -> Double? {
        guard DockHolidayCalendar.effects(on: date).countdown,
              let countdown = DockHolidayCalendar.countdown(forYearOf: date) else { return nil }
        let elapsed = date.timeIntervalSince(countdown.start)
        guard elapsed >= 0, elapsed < DockHolidayCalendar.countdownLength else { return nil }
        return elapsed / DockHolidayCalendar.countdownLength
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
