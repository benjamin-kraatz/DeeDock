import SwiftUI

/// Composes app buttons, the pinned-section separator, and labels in a stable canvas.
///
/// Sizes and positions come from the same layout snapshot. App identity survives section moves,
/// and the existing spring applies to the whole surface rather than separate icon subtrees.
struct DockSurfaceView: View {
    let slots: [DockRenderSlot]
    let launchingIDs: Set<String>
    let selectedTarget: DockEntryID?
    let keyboardFocus: Bool
    let showsLabel: Bool
    let layout: DockGeometry.Layout
    let sizes: [CGFloat]
    let surface: CGRect
    /// Visible viewport expressed in the scrollable canvas coordinate space.
    let viewport: CGRect
    @Binding var hoveredID: DockEntryID?
    let reduceMotion: Bool
    let reduceTransparency: Bool
    let primaryAppAction: (DockItem) -> Void
    let openApp: (DockItem) -> Void
    let togglePin: (DockItem) -> Void
    let interaction: DockInteraction
    /// Reports actual button geometry, including during animation, for native click passthrough.
    let iconFrameChanged: (String, CGRect?) -> Void

    /// The launcher's glass stands in for the dock's while the two crossfade. Drawing both would
    /// stack two translucent materials, which reads as every surface brightening.
    var drawsBackground = true
    var menuTracking: (Bool) -> Void = { _ in }
    var accessibilityFocus: (String, Bool) -> Void = { _, _ in }

    private var opacity: DockAppearanceOpacity {
        DockAppearanceOpacity(
            settings: interaction.idleFade.settings,
            idleFraction: interaction.idleFade.fraction,
            reduceTransparency: reduceTransparency
        )
    }

    var body: some View {
        // Computed once per pass. Each slot and separator reads it, and this body runs on every
        // pointer move over the dock and every auto-hide frame.
        let centers = layout.centers(sizes: sizes)
        let menuTarget = interaction.contextMenuTarget
        ZStack(alignment: .topLeading) {
            if drawsBackground, let islands = interaction.islands, layout.islands != nil {
                DockIslandBackgrounds(
                    presentation: islands,
                    layout: layout,
                    sizes: sizes,
                    cornerRadius: interaction.idleFade.settings.cornerRadius,
                    idleOpacity: opacity.background,
                    idleAnimation: interaction.idleFade.animation,
                    reduceTransparency: reduceTransparency
                )
            } else if drawsBackground {
                DockBackgroundView(
                    reduceTransparency: reduceTransparency,
                    cornerRadius: min(
                        interaction.idleFade.settings.cornerRadius,
                        min(surface.width, surface.height) / 2
                    ),
                    idleOpacity: opacity.background
                )
                .animation(
                    interaction.idleFade.animation,
                    value: opacity.background
                )
                .frame(width: surface.width, height: surface.height)
                .position(x: surface.midX, y: surface.midY)
            }
            // DOKK Winter rests on the glass, so it follows the glass: gone while the launcher's
            // material stands in, and dimmed with the background's idle fade.
            if drawsBackground, interaction.winter.mode != .off, !slots.isEmpty, opacity.background > 0 {
                // Its frames draw in AppKit layers, which run the glass's fade themselves.
                DockWinterOverlay(settings: interaction.winter, layout: layout, sizes: sizes,
                                  cornerRadius: CGFloat(interaction.idleFade.settings.cornerRadius),
                                  interaction: interaction, reduceMotion: reduceMotion,
                                  opacity: opacity.background,
                                  fadeDuration: interaction.idleFade.animation == nil ? 0 : interaction.idleFade.animationDuration)
            }
            if slots.isEmpty {
                Text(.dockEmptyState)
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(
                        width: max(1, surface.width - 8),
                        height: max(1, surface.height - 8)
                    )
                    .minimumScaleFactor(0.7)
                    .position(x: surface.midX, y: surface.midY)
            }
            ForEach(layout.separatorIndices.sorted(), id: \.self) { index in
                if index < centers.count {
                    let icon = layout.iconFrame(
                        centerAlong: centers[index],
                        size: layout.iconSize
                    )
                    let position = centers[index] - sizes[index] / 2 - 12
                    Rectangle().fill(.primary.opacity(0.18))
                        .animation(interaction.idleFade.animation) {
                            $0.opacity(opacity.background)
                        }
                        .frame(
                            width: layout.edge.isVertical
                                ? layout.iconSize * 0.65 : 1,
                            height: layout.edge.isVertical
                                ? 1 : layout.iconSize * 0.65
                        )
                        .position(
                            x: layout.edge.isVertical ? icon.midX : position,
                            y: layout.edge.isVertical
                                ? position
                                : icon.midY + (layout.edge == .top ? -3 : 3)
                        )
                        .accessibilityHidden(true)
                }
            }
            AppMeltDockBackgrounds(slots: slots, layout: layout, sizes: sizes,
                                   opacity: opacity.background, reduceTransparency: reduceTransparency)
            ForEach(Array(slots.enumerated()), id: \.element.id) {
                index,
                slot in
                if index < sizes.count {
                    let frame = layout.buttonFrame(
                        centerAlong: centers[index],
                        size: sizes[index]
                    )
                    let iconFrame = layout.iconFrame(
                        centerAlong: centers[index],
                        size: sizes[index]
                    )
                    DockEntryView(
                        slot: slot,
                        size: sizes[index],
                        launching: slot.item.map {
                            launchingIDs.contains($0.id)
                        } ?? false,
                        selected: keyboardFocus
                            && selectedTarget == slot.target,
                        interaction: interaction,
                        reduceTransparency: reduceTransparency,
                        primaryAppAction: primaryAppAction,
                        openApp: openApp,
                        togglePin: togglePin,
                        menuTracking: { tracking in
                            if tracking {
                                interaction.contextMenuTarget = slot.target
                            } else if interaction.contextMenuTarget == slot.target {
                                interaction.contextMenuTarget = nil
                            }
                            menuTracking(tracking)
                        },
                        accessibilityFocus: accessibilityFocus
                    )
                    .modifier(DockContextMenuSpotlight(
                        role: menuTarget == nil ? .none : (menuTarget == slot.target ? .owner : .receded),
                        reduceTransparency: reduceTransparency
                    ))
                    // A menu owner keeps its line-icon glow after the pointer moves onto the menu.
                    .environment(\.dockTileHovered, slot.target != nil
                        && (hoveredID == slot.target || menuTarget == slot.target))
                    .environment(\.dockIslandTint, interaction.islands?.color(forSlot: index)?.color(brightness: 0.95))
                    .onHover { inside in
                        if inside {
                            hoveredID = slot.target
                        } else if hoveredID == slot.target {
                            hoveredID = nil
                        }
                    }
                    .onGeometryChange(for: DockEntryFrames.self) {
                        DockEntryFrames(
                            root: $0.frame(in: .named("dockRoot")),
                            canvas: $0.frame(in: .named("dockCanvas"))
                        )
                    } action: { frames in
                        guard let target = slot.target else { return }
                        iconFrameChanged(target.hitID, frames.root)
                        interaction.setRenderedFrame(frames.canvas, for: target)
                    }
                    .onDisappear {
                        guard let target = slot.target else { return }
                        iconFrameChanged(target.hitID, nil)
                        interaction.setRenderedFrame(nil, for: target)
                    }
                    .id(slot.id)
                    .position(
                        x: slot.item == nil && slot.target == nil
                            ? iconFrame.midX : frame.midX,
                        y: slot.item == nil && slot.target == nil
                            ? iconFrame.midY : frame.midY
                    )
                }
            }
            // DOKK Holidays sit above the icons so the cable can lift over a magnified one. Like
            // winter, they follow the glass and its idle fade, and only the main display's dock
            // shows them unless winter is on for every display.
            if drawsBackground, interaction.winter.showsHolidays, layout.edge == .bottom, !slots.isEmpty,
               opacity.background > 0 {
                DockHolidayOverlay(settings: interaction.winter, layout: layout, sizes: sizes,
                                   tiles: slots.prefix(sizes.count).map {
                                       DockHolidayIcon(id: $0.id, tint: interaction.holidayTint(forSlot: $0.id, icon: $0.icon))
                                   },
                                   cornerRadius: CGFloat(interaction.idleFade.settings.cornerRadius),
                                   interaction: interaction, reduceMotion: reduceMotion, opacity: opacity.background,
                                   fadeDuration: interaction.idleFade.animation == nil ? 0 : interaction.idleFade.animationDuration)
            }
            DockCanvasOverlays(
                slots: slots,
                hovered: hoveredID,
                selected: keyboardFocus ? selectedTarget : nil,
                // The open menu already names its tile.
                tooltipsEnabled: showsLabel && menuTarget == nil,
                layout: layout,
                viewport: viewport,
                interaction: interaction,
                reduceMotion: reduceMotion,
                reduceTransparency: reduceTransparency
            )
        }
        .frame(width: layout.canvasSize.width, height: layout.canvasSize.height)
        .coordinateSpace(name: "dockCanvas")
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.18),
            value: slots.map(\.id)
        )
        .animation(
            reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86),
            value: slots.compactMap { $0.melt?.id }
        )
        .animation(
            reduceMotion
                ? nil : .interpolatingSpring(stiffness: 300, damping: 30),
            value: sizes
        )
    }
}

/// Soap bubbles and tooltips, which follow the rendered tile frames.
///
/// Magnification moves tile frames, and `DockInteraction` republishes `renderedFrames` a turn
/// after layout. Reading them here, rather than in ``DockSurfaceView``'s body, keeps that second
/// publication from re-running the whole surface on every pointer move.
private struct DockCanvasOverlays: View {
    let slots: [DockRenderSlot]
    let hovered: DockEntryID?
    let selected: DockEntryID?
    let tooltipsEnabled: Bool
    let layout: DockGeometry.Layout
    /// Visible viewport in canvas coordinates.
    let viewport: CGRect
    let interaction: DockInteraction
    let reduceMotion: Bool
    let reduceTransparency: Bool

    var body: some View {
        let frames = interaction.renderedFrames
        // Canvas space, same as tooltips, so a scrolled pin still owns its burst.
        DockSoapBubbleOverlay(
            bursts: interaction.soapBubbles.bursts,
            frames: frames,
            enabled: interaction.soapBubbles.isEnabled
        )
        DockTooltipsOverlay(
            slots: slots,
            frames: frames,
            hovered: hovered,
            selected: selected,
            enabled: tooltipsEnabled,
            layout: layout,
            viewport: viewport,
            interaction: interaction,
            reduceMotion: reduceMotion,
            reduceTransparency: reduceTransparency
        )
    }
}
