import AppKit
import Foundation
import Observation

/// Per-panel geometry shared between SwiftUI presentation and AppKit pointer handling.
@MainActor @Observable
final class DockInteraction {
    var appMelt: AppMeltController?
    /// Opens the DOKK Hub from this dock's DOKK tile, or closes it when it is open and anchored.
    @ObservationIgnored var openLauncher: (() -> Void)?
    /// Shared local-history scrub. Nil in previews that do not browse history.
    var timeline: DockTimelineController?
    @ObservationIgnored var actionTiles: ActionTilesController?
    var badges: DockBadgeController?
    /// Shared notification feed. The tile reads its unread count here. Nil in previews.
    var notificationFeed: NotificationFeedController?
    /// Shared plugins. Plugin tiles read their badge and status here. Nil in previews.
    var plugins: DockPluginController?
    /// When true, notification badges draw their count. Off draws a red dot.
    /// VoiceOver still reads the count from the badge label.
    var showAppBadgeCounts = false
    /// Waiting-update pip on this dock's glass. Nil in previews.
    var updateAwareness: UpdateAwarenessStore?
    /// Optional soap-bubble bursts for pin click and drop. Owned per panel.
    let soapBubbles = DockSoapBubbleController()
    /// The **Auto-Hide** and **Position** group that tile menus add above **Settings…**, or inside
    /// their **Dock** submenu. Its `grouped` flag also picks the app tile menu's layout.
    let arrangementMenu = DockArrangementMenu()
    @ObservationIgnored var openBadgeMemory: ((DockItem) -> Void)?
    let tooltips = DockTooltipController()
    var tooltipPreset: DockTooltipPreset = .classic
    var suppressTooltips = false
    @ObservationIgnored var toggleSection: (() -> Void)?
    let idleFade = DockIdleFadeController()
    /// Per-display running marker appearance, separate from layout and keyboard focus.
    var runningIndicatorStyle: DockSettings.RunningIndicatorStyle = .dot
    /// Per-display artwork style. Tiles look up line glyphs only while this is `line`.
    var iconStyle: DockIconStyle = .native
    /// When this dock's line glyphs play their motion.
    var lineIconMotion = DockSettings.defaults.lineIconMotion
    /// The DOKK Hub's tile state (open, detached, transfer progress, pulse), shared by every dock.
    /// Nil in previews, which draw the resting tile.
    var hubTile: HubTileState?
    /// The saved preference for animated running indicators. Only Stardust uses it.
    var animateIndicators = DockSettings.defaults.animateIndicators
    /// Whether this panel currently paints anything. A hidden dock schedules no indicator
    /// frames; the owner keeps this in step with the visibility controller.
    var exposesContent = true
    var launchAnimation = DockSettings.defaults.launchAnimation
    /// Shared launch signals; each dock supplies its own animation preference.
    var applicationCatalog: ApplicationCatalog?
    var dragProposal: DockDragProposal?
    var dragActive = false
    var dragSourceID: String?
    var dragMessage: LocalizedStringResource?
    var documentTargetID: String?
    /// The tile whose context menu is open, which the surface spotlights; nil while no menu tracks.
    var contextMenuTarget: DockEntryID?
    /// Island spans, colours, and style while DOKK Islands are on; nil draws one glass surface.
    var islands: DockIslandPresentation?
    /// Snow cap, frost, and snowfall preferences. The overlay decides each day whether they show.
    var winter = DockWinterSettings()
    /// The latest left click on this dock while winter is on, which knocks snow off the clicked icon.
    var winterTap: DockWinterTap?
    /// DOKK Holidays parts that take clicks (the hat, the cable's controller, plug, and outlet), in
    /// panel content coordinates. The holiday overlay replaces them every frame it draws; the panel
    /// adds them to its click regions, and everywhere else stays click-through.
    @ObservationIgnored var holidayHitRects: [CGRect] = []
    /// The press that started on a holiday part, followed while the button is down and kept for
    /// the frame that sees it released. Nil when no holiday part has been pressed.
    var holidayGrab: DockHolidayGrab?
    /// The latest app launch from this dock, so the Lichterkette can send a pulse from its tile.
    var holidayLaunch: DockHolidayLaunch?
    /// Holiday tints sampled from tile icons, keyed by slot identity. Shared by the overlay's bulbs
    /// and the panel's fireworks, and sampled once per tile.
    @ObservationIgnored private var holidayTints: [String: DockHolidayTint] = [:]
    /// Island edits from the context menu, keyed by the pin the menu was opened on.
    @ObservationIgnored var canSplitIsland: ((String) -> Bool)?
    @ObservationIgnored var splitIsland: ((String) -> Void)?
    @ObservationIgnored var canMergeIsland: ((String, Int) -> Bool)?
    @ObservationIgnored var mergeIsland: ((String, Int) -> Void)?
    @ObservationIgnored var islandTint: ((String) -> DockIslandTint?)?
    @ObservationIgnored var setIslandTint: ((String, DockIslandTint) -> Void)?
    @ObservationIgnored var resetIslands: (() -> Void)?
    var trashTargeted = false
    var shelfTargeted = false
    /// The volume tile a file drag is over, which highlights to show it will receive the drop.
    var volumeTargetID: String?
    /// Per tile hit ID, how many things have landed in it; each increment plays the arrival bounce.
    var arrivals: [String: Int] = [:]
    var springEmphasized = false
    @ObservationIgnored var openFiles: ((DockItem) -> Void)?
    @ObservationIgnored var applicationMenuSnapshot: ((DockItem) -> ApplicationMenuSnapshot)?
    @ObservationIgnored var beginApplicationWindowDiscovery: ((DockItem, ApplicationMenuSnapshot, @escaping (ApplicationWindowMenuState) -> Void) -> UUID?)?
    @ObservationIgnored var cancelApplicationWindowDiscovery: ((UUID) -> Void)?
    @ObservationIgnored var performApplicationMenuAction: ((ApplicationMenuAction, DockItem) -> Void)?
    /// Whether a context menu should wait for the app's macOS Dock rows. False keeps it instant.
    @ObservationIgnored var canReadApplicationDockMenu: ((DockItem) -> Bool)?
    @ObservationIgnored var readApplicationDockMenu: ((DockItem) async -> [SystemDockMenuEntry])?
    @ObservationIgnored var pressApplicationDockMenuEntry: ((SystemDockMenuEntry, DockItem) -> Void)?
    @ObservationIgnored var windowPeekHoverChanged: ((DockItem?) -> Void)?
    @ObservationIgnored var openWindowPeek: ((DockItem) -> Void)?
    @ObservationIgnored var openFolder: ((FolderDockItem, Bool) -> Void)?
    @ObservationIgnored var stageFolderOnShelf: ((FolderDockItem) -> Void)?
    /// Opens the folder or Downloads stack in the DOKK Hub's Files tab.
    @ObservationIgnored var openFolderInHub: ((FolderDockItem) -> Void)?
    /// Per-display policy for DeeDock's own Empty Trash warning.
    var confirmsTrashEmpty = DockSettings.defaults.confirmBeforeEmptyingTrash
    @ObservationIgnored var openTrash: (() -> Void)?
    @ObservationIgnored var emptyTrash: (() -> Void)?
    @ObservationIgnored var openShelf: (() -> Void)?
    @ObservationIgnored var openNotificationFeed: (() -> Void)?
    /// Opens Harbor, or closes it when it is open.
    @ObservationIgnored var openHarbor: (() -> Void)?
    /// Runs a plugin tile's click action: its panel, or its app. Keyed by the plugin's bundle identifier.
    @ObservationIgnored var openPlugin: ((String) -> Void)?
    /// Opens or closes a plugin's panel regardless of the plugin's click action.
    @ObservationIgnored var togglePluginPanel: ((String) -> Void)?
    /// Whether this dock's panel for the plugin is open, for the menu's Open/Close title.
    @ObservationIgnored var isPluginPanelOpen: ((String) -> Bool)?
    /// Routes the next Settings window to the Plugins page.
    @ObservationIgnored var preparePluginSettings: (() -> Void)?
    @ObservationIgnored var clearNotificationFeed: (() -> Void)?
    /// Routes the next Settings window to the notification feed page.
    @ObservationIgnored var prepareNotificationFeedSettings: (() -> Void)?
    @ObservationIgnored var openUpdate: ((UpdateDockItem) -> Void)?
    /// Opens a volume's contents as a stack.
    @ObservationIgnored var openVolume: ((VolumeDockItem) -> Void)?
    /// Opens the volume in the DOKK Hub's Files tab.
    @ObservationIgnored var openVolumeInHub: ((VolumeDockItem) -> Void)?
    /// Starts an eject, including any confirmation the volume needs.
    @ObservationIgnored var ejectVolume: ((VolumeDockItem) -> Void)?
    /// Reports the volume tile under the pointer, or nil when the pointer leaves it.
    @ObservationIgnored var volumeHoverChanged: ((VolumeDockItem?) -> Void)?
    @ObservationIgnored var beginVolumeDrag: ((VolumeDockItem, NSView, NSEvent) -> Void)?
    /// Hides the drive from every dock. It stays mounted and can be shown again in Settings.
    @ObservationIgnored var hideVolume: ((VolumeDockItem) -> Void)?
    /// Routes the next Settings window to the Drives page.
    @ObservationIgnored var prepareVolumeSettings: (() -> Void)?
    @ObservationIgnored var canMoveVolume: ((String, Int) -> Bool)?
    /// Moves a drive by a number of positions among the drives this dock shows.
    @ObservationIgnored var moveVolume: ((String, Int) -> Void)?
    @ObservationIgnored var pasteToShelf: (() -> Void)?
    @ObservationIgnored var canPasteToShelf: (() -> Bool)?
    @ObservationIgnored var openSessionCapsules: (() -> Void)?
    @ObservationIgnored var openSessionCapsule: ((UUID) -> Void)?
    @ObservationIgnored var resumeSessionCapsule: ((UUID) -> Void)?
    @ObservationIgnored var deleteSessionCapsule: ((UUID) -> Void)?
    @ObservationIgnored var clearShelf: (() -> Void)?
    @ObservationIgnored var canMoveUtility: ((String, Int) -> Bool)?
    @ObservationIgnored var moveUtility: ((String, Int) -> Void)?
    @ObservationIgnored var beginUtilityDrag: ((DockRenderSlot, NSView, NSEvent) -> Void)?
    @ObservationIgnored var beginShelfDrag: ((NSView, NSEvent) -> Void)?
    @ObservationIgnored var removePin: ((String) -> Void)?
    @ObservationIgnored var setFolderPresentation: ((UUID, FolderStackPresentation) -> Void)?
    var scrollOffset: CGFloat = 0
    var scrollRequest: CGFloat = 0
    /// Selects this panel's display before SwiftUI opens the Settings scene.
    @ObservationIgnored var prepareSettings: (() -> Void)?
    @ObservationIgnored var sourceTrackingChanged: ((Bool) -> Void)?
    @ObservationIgnored var beginDrag: ((DockItem, NSView, NSEvent) -> Void)?
    @ObservationIgnored var beginFolderDrag: ((FolderDockItem, NSView, NSEvent) -> Void)?
    @ObservationIgnored var movePin: ((String, Int) -> Void)?
    @ObservationIgnored var canMovePin: ((String, Int) -> Bool)?
    @ObservationIgnored var copyPin: ((DockPin, String) -> Void)?
    var pinDestinations: [DockPinDestination] = []
    @ObservationIgnored var scrollChanged: (() -> Void)?
    var contentOrigin = CGPoint.zero
    var windowSize = CGSize(width: 800, height: 248)
    @ObservationIgnored var menuTrackingChanged: ((Bool) -> Void)?
    @ObservationIgnored var accessibilityFocusChanged: ((String, Bool) -> Void)?

    /// Current resting layout for this panel’s ordered items and display width.
    var layout = DockGeometry.layout(count: 0, favoriteCount: 0, availableLength: 800)
    /// Pointer in panel-local, top-left-origin points; nil outside the surface and exposed app buttons.
    var pointer: CGPoint?
    /// Whether `pointer` is non-nil, published separately so hover clearing does not observe
    /// every pointer move. Kept in step by `setPointer`.
    private(set) var pointerInside = false
    /// Re-evaluates click passthrough when painted regions change under a stationary pointer.
    @ObservationIgnored var geometryDidChange: (() -> Void)?
    /// Canvas-space frames published once per layout turn for tooltip placement.
    private(set) var renderedFrames: [DockEntryID: CGRect] = [:]
    @ObservationIgnored private var pendingRenderedFrames: [DockEntryID: CGRect] = [:]
    @ObservationIgnored private var geometryRefreshTask: Task<Void, Never>?
    /// Painted dock bounds in panel-local, top-left-origin points, clipped to the viewport.
    @ObservationIgnored var surfaceRect = CGRect.zero {
        didSet {
            if oldValue != surfaceRect { scheduleGeometryRefresh() }
        }
    }
    /// Separate icon bounds preserve clicks above the glass without capturing empty space between apps.
    @ObservationIgnored private var acceptedHitIDs: Set<String>?
    @ObservationIgnored private(set) var iconRects: [String: CGRect] = [:]

    /// Updates a viewport-clipped button frame; nil removes a disappearing app's hit region.
    func setIconRect(_ rect: CGRect?, for id: String) {
        guard rect == nil || acceptedHitIDs?.contains(id) != false else { return }
        guard iconRects[id] != rect else { return }
        iconRects[id] = rect
        scheduleGeometryRefresh()
    }

    /// Collects tooltip geometry without feeding every animated icon frame back into SwiftUI.
    func setRenderedFrame(_ frame: CGRect?, for target: DockEntryID) {
        guard frame == nil || acceptedHitIDs?.contains(target.hitID) != false else { return }
        guard pendingRenderedFrames[target] != frame else { return }
        pendingRenderedFrames[target] = frame
        scheduleGeometryRefresh()
    }

    /// Removed entries stop capturing clicks immediately, including while their exit artwork animates.
    func retainHitRegions(_ ids: Set<String>) {
        acceptedHitIDs = ids
        let retainedIconRects = iconRects.filter { ids.contains($0.key) }
        let retainedRenderedFrames = pendingRenderedFrames.filter { ids.contains($0.key.hitID) }
        guard retainedIconRects != iconRects || retainedRenderedFrames != pendingRenderedFrames else { return }
        iconRects = retainedIconRects
        pendingRenderedFrames = retainedRenderedFrames
        scheduleGeometryRefresh()
    }

    /// Invalidates old hit regions before the panel changes coordinate systems.
    func resetGeometry() {
        setPointer(nil)
        iconRects.removeAll()
        pendingRenderedFrames.removeAll()
        surfaceRect = .zero
        errorRect = .zero
        scheduleGeometryRefresh()
    }

    /// The holiday tint for a tile: the DOKK tile fires a rainbow, and every other tile the colour
    /// sampled from its icon, or gold when it has none. Sampled once per slot identity.
    func holidayTint(forSlot id: String, icon: NSImage?) -> DockHolidayTint {
        if let tint = holidayTints[id] { return tint }
        let tint: DockHolidayTint = id == DockEntryID.launcher.hitID
            ? .rainbow : DockHolidayTint(icon.flatMap(DockIconTintSampler.color))
        if holidayTints.count > 256 { holidayTints.removeAll() }
        holidayTints[id] = tint
        return tint
    }

    /// Avoids invalidating the dock again when geometry resamples the same native pointer event.
    func setPointer(_ point: CGPoint?) {
        if pointer != point { pointer = point }
        // Observation skips an Equatable assignment that does not change the value, so views that
        // only care about inside/outside are not invalidated by every move.
        pointerInside = point != nil
    }

    /// Whether a panel-local point reaches the glass or an exposed application button.
    func containsDockPoint(_ point: CGPoint) -> Bool {
        surfaceRect.contains(point) || iconRects.values.contains { $0.contains(point) }
    }

    /// Error-banner hit region in the same coordinates; zero when no banner is visible.
    @ObservationIgnored var errorRect = CGRect.zero {
        didSet {
            if oldValue != errorRect { scheduleGeometryRefresh() }
        }
    }

    /// Cancels the deferred geometry publication owned by this panel.
    func stopGeometryUpdates() {
        geometryRefreshTask?.cancel()
        geometryRefreshTask = nil
    }

    private func scheduleGeometryRefresh() {
        guard geometryRefreshTask == nil else { return }
        // SwiftUI reports each magnifying entry separately during layout. Publish their latest
        // frames together after that pass so pointer resampling cannot recursively start layout.
        geometryRefreshTask = Task { @MainActor [weak self] in
            await Task.yield()
            guard let self, !Task.isCancelled else { return }
            geometryRefreshTask = nil
            if renderedFrames != pendingRenderedFrames {
                renderedFrames = pendingRenderedFrames
            }
            geometryDidChange?()
        }
    }
}
