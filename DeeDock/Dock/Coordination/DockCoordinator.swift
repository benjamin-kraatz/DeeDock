import AppKit
import ApplicationServices
import Observation

/// Application lifetime owner for display reconciliation, global pointer events, and exclusive keyboard focus.
@MainActor @Observable
final class DockCoordinator {
    let localHistory = DockLocalHistoryStore()
    /// Collected notification banners, shared by every display's feed tile and Settings.
    let notificationFeed = NotificationFeedController()
    /// DOKK's plugins: discovery, pins, and one session per pinned plugin, shared by every dock and Settings.
    let plugins = DockPluginController()
    let timeline: DockTimelineController
    let actionTiles = ActionTilesController()
    let fileDestinations = LauncherFileDestinationsStore()
    let settings: DockSettingsStore
    let profiles: DisplayProfilesStore
    let discovery = DiscoveryController()
    let zonePreview = DockZonePreviewController()
    let displayIndicator = DisplaySelectionIndicatorController()
    /// The macOS Dock switch. Quitting restores it through the app delegate, not `stop()`.
    let systemDockTuck = SystemDockTuckController()
    private let systemDockMenus = SystemDockMenuReader()
    /// One-shot navigation consumed by Settings, including when its window is first created.
    var settingsDisplayRequest: String?
    /// One-shot route used by Window Peek's permission fallback.
    var settingsFeaturesRequest = false
    /// One-shot route opened from a drive tile's Manage Drives command.
    var settingsDrivesRequest = false
    /// One-shot route to the notification feed page, from its tile, popover, or Discovery.
    var settingsNotificationFeedRequest = false
    /// One-shot route to the Harbor page, from Harbor's Accessibility notice.
    var settingsHarborRequest = false
    /// One-shot route to Robi's page, from Robi's card or Discovery.
    var settingsRobiRequest = false
    /// One-shot route to Lookout's section, from the Files search's Lookout status chip.
    var settingsLookoutRequest = false
    /// One-shot route to the Plugins section, from a plugin tile's menu or panel.
    var settingsPluginsRequest = false
    /// One-shot route to the Flix Files section, from its tile's menu or panel.
    var settingsFlixRequest = false
    /// Flix Files: the activity stream behind its dock tile, shortcut, and panel.
    let flix: FlixCoordinator
    /// The app-grouped window overview, shared by every display.
    let harbor = HarborCoordinator()
    /// Robi on the focused window. Opt-in; started with the coordinator and inert while off.
    let robi = RobiController()
    /// The Vapor orb. Opt-in from the menu bar; while off only its launch recovery runs.
    let vapor = VaporCoordinator()
    /// The one DOKK Hub (Apps, Windows, Files), opened from any display's DOKK tile.
    @ObservationIgnored let hub: HubCoordinator
    @ObservationIgnored private var suspensionObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var accessibilityObserver: NSObjectProtocol?
    private(set) var enabledDisplays: [DisplaySnapshot] = []
    var canFocus: Bool { !enabledDisplays.isEmpty }
    /// Shared with the updater so every dock can draw the waiting-update pip.
    var updateAwareness: UpdateAwarenessStore? {
        didSet { refreshPanels(); trackUpdateTile() }
    }
    /// Opens the Update window or the changelog for the dock's update tile.
    @ObservationIgnored var openUpdateTile: ((UpdateDockItem) -> Void)?

    /// Rebuilds every dock when the update tile appears, changes state, or goes away.
    /// Observation fires once, so each change registers the next one.
    private func trackUpdateTile() {
        withObservationTracking { _ = updateAwareness?.dockItem } onChange: { [weak self] in
            Task { @MainActor in
                self?.refreshPanels()
                self?.trackUpdateTile()
            }
        }
    }

    /// Main-display screen for the update callout. Falls back to `NSScreen.main`.
    var primaryEnabledScreen: NSScreen? {
        let primary = enabledDisplays.first(where: \.isPrimary) ?? enabledDisplays.first
        guard let primary else { return NSScreen.main }
        return NSScreen.screens.first { screen in
            let number = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
            return number == primary.runtimeID
        } ?? NSScreen.main
    }

    /// Strict idle-install gates plus picker, popover, Window Peek, and menu tracking.
    var updateIdleGate: UpdateIdleGate {
        UpdateIdleGate(
            isDragging: dragging.isDragging,
            isFilePickerActive: filePicker.isActive,
            isPopoverOpen: popovers.isOpen,
            isMenuTracking: panels.values.contains(where: \.isMenuTracking),
            isWindowPeekOpen: windowPeeks.isOpen,
            // Without any dock there is nothing a relaunch could interrupt.
            secondsSinceDockUse: panels.values.map(\.secondsSinceUse).min() ?? .greatestFiniteMagnitude
        )
    }

    /// Hides the main-display callout while the pointer is in a dock interaction.
    var isUpdateAwarenessBlocked: Bool {
        dragging.isDragging || filePicker.isActive || popovers.isOpen
            || panels.values.contains(where: \.isMenuTracking) || windowPeeks.isOpen
    }
    @ObservationIgnored private let dragging = DockDragCoordinator()
    /// Drop to Place, its window memory, and Unpin Undo. Driven by `dragging`.
    @ObservationIgnored private let dropToPlace = DropToPlaceController()
    @ObservationIgnored private let popovers = DockPopoverPresenter()
    @ObservationIgnored private let folderStacks: FolderStackCoordinator
    @ObservationIgnored private let shelves: ShelfCoordinator
    let appMelt = AppMeltController()
    @ObservationIgnored private let fusion: FusionCoordinator
    @ObservationIgnored private let sessionCapsules: SessionCapsuleCoordinator
    @ObservationIgnored private let notificationFeedPopover: NotificationFeedCoordinator
    @ObservationIgnored private let pluginPanels: DockPluginPanelCoordinator
    @ObservationIgnored private let shelfSemanticWarmup: ShelfSemanticWarmupController
    @ObservationIgnored private let filePicker = DockFilePickerController(makePicker: { DockNativeFilePicker() })
    private let badges = DockBadgeController()
    var badgeMemory: BadgeMemoryStore { badges.memory }
    @ObservationIgnored private lazy var badgeMemoryWindow = BadgeMemoryWindowController(memory: badges.memory)
    @ObservationIgnored private let catalog: ApplicationCatalog
    var launcherSuggestions: LauncherSuggestionsStore { catalog.suggestions }
    var suggestionSurvey: LauncherSuggestionSurvey { catalog.suggestionSurvey }
    var launcherApplications: [LauncherApplication] { catalog.launcherLibrary.applications }
    @ObservationIgnored private let trash = TrashController()
    @ObservationIgnored private let shelf = ShelfController()
    /// Mounted drives and their shared arrangement. Settings reads both to manage drive order.
    @ObservationIgnored let volumes = VolumeController()
    /// Island arrangements per display, edited from docks and Settings.
    let islandPlans = DockIslandPlanStore()
    @ObservationIgnored private let volumeDock: VolumeDockCoordinator
    @ObservationIgnored private let capsules = SessionCapsuleController()
    @ObservationIgnored private let applicationMenus: ApplicationMenuController
    let peekHistory = PeekHistoryStore.live()
    @ObservationIgnored private let windowPeeks: WindowPeekCoordinator
    @ObservationIgnored private let displayService = DisplayService()
    @ObservationIgnored private let occupancy = DisplayApplicationOccupancy()
    @ObservationIgnored private var panels: [String: DockPanelController] = [:]
    @ObservationIgnored private var monitors: [Any] = []
    @ObservationIgnored private var focusedID: String?
    @ObservationIgnored private var previousApplication: NSRunningApplication?
    @ObservationIgnored private var lastExternalApplication: NSRunningApplication?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var reconciling = false
    /// The displays last reported to analytics; nil until the launch arrangement is known.
    @ObservationIgnored private var reportedDisplayIDs: Set<String>?
    @ObservationIgnored private var occupancySuspended = false
    /// Whether this launch is the first on this Mac: no settings, display profiles, or tour record
    /// existed when the coordinator was created. Read once, because this launch writes those keys.
    @ObservationIgnored private let isNewInstall: Bool

    init(windowAccess: WindowAccessController, screenCapture: ScreenCaptureAccessController) {
        // First, before the migration and the stores below can write the keys it reads.
        isNewInstall = !AnalyticsConsentStore.hasEarlierLaunch(in: .standard)
        // Must run before the stores below read the keys it writes.
        DockModesMigration().run()
        let settings = DockSettingsStore(repository: DockSettingsRepository())
        self.settings = settings
        profiles = DisplayProfilesStore(defaults: settings, repository: DisplayProfilesRepository())
        let applicationService = ApplicationService()
        let backgroundApplications = BackgroundApplicationMonitor()
        // The feature is silent when macOS's background state cannot be read; only this count records it.
        backgroundApplications.didBecomeUnavailable = { reason in
            Analytics.track(.backgroundAppsUnavailable(reason: AnalyticsBackgroundAppsUnavailability(reason)))
        }
        catalog = ApplicationCatalog(service: applicationService, launcherHistory: LauncherHistory(),
                                     suggestions: LauncherSuggestionsStore(), launcherFavorites: LauncherFavorites(),
                                     surveyDefaults: .standard, backgroundMonitor: backgroundApplications)
        hub = HubCoordinator(launcher: LauncherState(catalog: catalog), openRadar: { [harbor] in harbor.toggle() })
        flix = FlixCoordinator.live()
        let menus = ApplicationMenuController(
            access: windowAccess,
            applications: ApplicationMenuService(applications: applicationService, catalog: catalog),
            windows: AccessibilityApplicationWindowService()
        )
        applicationMenus = menus
        windowPeeks = WindowPeekCoordinator(menus: menus, screenCapture: screenCapture, applications: catalog.service,
                                            history: peekHistory)
        let semanticStacks = CoalescingSemanticStackOrganizer(
            base: FoundationModelsSemanticStackOrganizer()
        )
        timeline = DockTimelineController(history: localHistory)
        folderStacks = FolderStackCoordinator(presenter: popovers, organizer: semanticStacks)
        volumeDock = VolumeDockCoordinator(volumes: volumes, folderStacks: folderStacks)
        fusion = FusionCoordinator(shelf: shelf)
        shelves = ShelfCoordinator(shelf: shelf, presenter: popovers, organizer: semanticStacks)
        sessionCapsules = SessionCapsuleCoordinator(capsules: capsules, presenter: popovers,
                                                    screenCapture: screenCapture)
        notificationFeedPopover = NotificationFeedCoordinator(feed: notificationFeed, presenter: popovers,
                                                              catalog: catalog)
        pluginPanels = DockPluginPanelCoordinator(plugins: plugins, presenter: popovers)
        let shelf = self.shelf
        shelfSemanticWarmup = ShelfSemanticWarmupController(organizer: semanticStacks) {
            let items = shelf.ordered
            let accesses = shelf.resolveAll()
            let accessByID = Dictionary(uniqueKeysWithValues: accesses.map { ($0.id, $0) })
            let inputs = ShelfSemanticRequestBuilder.inputs(for: items, accessByID: accessByID)
            guard inputs.count >= 4 else { return nil }
            let candidates = await SemanticStackMetadataLoader.candidates(from: inputs)
            withExtendedLifetime(accesses) {}
            guard !Task.isCancelled, candidates.count >= 4 else { return nil }
            return ShelfSemanticRequestBuilder.request(candidates: candidates)
        }
        timeline.applyPreview = { [weak self] id, pins in
            self?.panels[id]?.store.applyTimelinePreview(pins)
        }
        timeline.clearPreview = { [weak self] id in
            self?.panels[id]?.store.clearTimelinePreview()
        }
        localHistory.replayEnabledDidChange = { [weak self] in
            self?.timeline.replayPreferenceDidChange()
        }
        timeline.onEnd = { [weak self] in
            self?.panels.values.forEach { $0.refreshLayout() }
            self?.endFocus(restore: true)
        }
    }

    func start() {
        guard !started else { return }
        started = true
        AtmosphereCleanup.runInBackground()
        robi.prepareSettingsRoute = { [weak self] in self?.settingsRobiRequest = true }
        robi.didUse = { [weak self] in self?.discovery.markUsed(.robi) }
        robi.start()
        occupancy.changed = { [weak self] in self?.refreshPanels() }
        actionTiles.changed = { [weak self] in self?.refreshPanels() }
        actionTiles.start()
        fileDestinations.start()
        localHistory.start()
        ClipboardMuseumCleanup.runInBackground()
        WindowMarkupTempCleanup.runInBackground()
        // Someone who already turned the feed on needs no announcement.
        if settings.value.showNotificationFeed { discovery.markUsed(.notificationFeed) }
        if settings.value.islands.isEnabled { discovery.markUsed(.islands) }
        if robi.store.settings.isEnabled { discovery.markUsed(.robi) }
        // Someone who turned Radar's shortcuts off has been to its settings, and the tip names a shortcut.
        if !settings.value.harborShortcutEnabled { discovery.markUsed(.harbor) }
        // Someone who turned Flix Files off has decided; the tip would only nag.
        if !flix.settings.isEnabled { discovery.markUsed(.flix) }
        // The grouped-menu tip is for people who knew the old menu. A new install never saw it, and
        // someone who turned grouping off has already found the switch.
        if isNewInstall || !settings.value.groupTileMenus { discovery.markUsed(.groupedTileMenus) }
        notificationFeedPopover.prepareSettings = { [weak self] in self?.settingsNotificationFeedRequest = true }
        configurePlugins()
        configureHarbor()
        configureHub()
        configureFlix()
        restorePendingUninstall()
        // Lookout indexes in the background while the app runs; it does nothing until it's set up and on.
        hub.lookout.start()
        notificationFeedPopover.keyboardDismissed = { [weak self] displayID in
            guard let self, focusedID == displayID else { return }
            endFocus(restore: false)
        }
        discovery.interactionBlocked = { [weak self] in
            guard let self else { return true }
            return dragging.isDragging || filePicker.isActive || panels.values.contains(where: \.isMenuTracking)
                || popovers.isOpen || focusedID != nil
        }
        discovery.targetScreen = { [weak self] in
            guard let self else { return nil }
            let screens = NSScreen.screens.filter { screen in
                let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                return self.enabledDisplays.contains { $0.runtimeID == id }
            }
            return screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? screens.first
        }
        discovery.openDestination = { [weak self] destination in
            guard let self else { return .none }
            switch destination {
            case .notificationFeed:
                return enableNotificationFeedFromDiscovery()
            case .islands:
                settings.update(\.islands.isEnabled, to: true)
                return .none
            case .robi:
                return enableRobiFromDiscovery()
            case .harbor:
                harbor.open()
                return .none
            case .flix:
                flix.openFromAnywhere()
                return .none
            case .groupedTileMenus:
                // The tip only informs. The controller already recorded use, so it never returns.
                return .none
            }
        }
        discovery.start()
        badgeMemory.start()
        appMelt.compareWindows = { [weak self] pair, windows in
            guard let self else { return }
            if pair.comparison == nil { pair.comparison = FusionCoordinator(shelf: self.shelf) }
            Analytics.track(.toolOpened(.fusion, trigger: .automatic))
            pair.comparison?.show(pair: windows)
        }
        appMelt.readDockApplication = { [weak self] in self?.dragging.meltApplication(from: $0) }
        appMelt.finishDockApplicationDrop = { [weak self] in self?.dragging.finishMeltDrop() }
        dragging.meltApplications = { [weak self] first, second in
            self?.appMelt.showSetup(first: first.url, second: second.url)
        }
        rememberExternal(NSWorkspace.shared.frontmostApplication)
        dragging.openSpringFolder = { [weak self] folder, panel in
            self?.folderStacks.show(folder, on: panel, keyboard: false, spring: true)
        }
        dragging.dropInFolder = { [weak self] info, folder, panel in
            self?.folderStacks.receive(info, folder: folder, on: panel) ?? false
        }
        dragging.openSpringVolume = { [weak self] volume, panel in
            self?.volumeDock.springOpen(volume, on: panel)
        }
        dragging.dropInVolume = { [weak self] info, volume, panel in
            self?.volumeDock.receive(info, volume: volume, on: panel) ?? false
        }
        dragging.documentHoverChanged = { [weak self] item, panel, documents in
            self?.windowPeeks.hoverFiles(item, on: panel, documents: documents)
        }
        dragging.deliverToLauncher = { [weak self] documents, panel in
            guard let self else { return }
            popovers.closeAll()
            hub.adoptFiles(.owned(documents, source: .drop), on: hubContext(for: panel.store.displayID))
        }
        shelves.useInLauncher = { [weak self] adoption, panel in
            guard let self else { return }
            popovers.closeAll()
            hub.adoptFiles(adoption, on: hubContext(for: panel.store.displayID))
        }
        dragging.chooseDocumentDestination = { [weak self] documents, item, panel in
            guard let self, item.isRunning,
                  panel.windowPeekContext(for: item.id)?.settings.windowPeekEnabled == true else {
                panel.store.errorMessage = .fileRouteDestinationUnavailable
                return
            }
            guard documents.urls.count <= WindowFileHandoffController.maximumFiles else {
                panel.store.errorMessage = .fileRouteInvalid
                return
            }
            windowPeeks.showKeyboard(item, on: panel, documents: documents)
        }
        dragging.springDragEnded = { [weak self] in
            self?.folderStacks.dragEnded()
            self?.windowPeeks.endFileDrag()
        }
        windowPeeks.actionDisplays = { [weak self] in self?.profiles.displays ?? [] }
        windowPeeks.validatedFileDrop = { [weak self] in self?.dragging.peekDocuments($0) }
        windowPeeks.fileDropAccepted = { [weak self] in self?.dragging.cancel() }
        windowPeeks.fileDragEnded = { [weak self] in self?.dragging.externalEnded() }
        windowPeeks.chooseFiles = { [weak self] item, panel in
            self?.openFiles(for: item, on: panel, routeThroughPeek: true)
        }
        folderStacks.keyboardDismissed = { [weak self] displayID in
            guard let self, focusedID == displayID else { return }
            endFocus(restore: false)
        }
        shelves.keyboardDismissed = { [weak self] displayID in
            guard let self, focusedID == displayID else { return }
            endFocus(restore: false)
        }
        sessionCapsules.keyboardDismissed = { [weak self] displayID in
            guard let self, focusedID == displayID else { return }
            endFocus(restore: false)
        }
        popovers.openChanged = { [weak self] open in
            if open {
                self?.hub.dismissAnchored()
                self?.windowPeeks.close(returnFocus: false)
                self?.volumeDock.cards.dismiss()
            }
            self?.panels.values.forEach { $0.holdPopover(open) }
        }
        windowPeeks.startMelt = { [weak self] window in
            self?.appMelt.showSetup(window: window)
        }
        windowPeeks.enlargeBlocked = { [weak self] in
            guard let self else { return true }
            return dragging.isDragging || appMelt.pairs.contains { $0.isDragging || $0.busy }
        }
        windowPeeks.addToFusion = { [weak self] window, panel, keyboard in
            Analytics.track(.toolOpened(.fusion, trigger: keyboard ? .keyboard : .click))
            self?.fusion.show(from: panel, keyboard: keyboard, matching: window)
        }
        fusion.restoreDockFocus = { [weak self] panel in
            guard let self, panels[panel.store.displayID] === panel else { return }
            endFocus(restore: false)
            previousApplication = lastExternalApplication
            focusedID = panel.store.displayID
            panel.focus()
        }
        windowPeeks.prepareSettings = { [weak self] _ in
            self?.settingsFeaturesRequest = true
        }
        windowPeeks.stageOnShelf = { [weak self] url in
            guard let self else { return 0 }
            return try shelf.add([url])
        }
        catalog.didChange = { [weak self] in self?.occupancy.invalidate(); self?.refreshPanels() }
        trash.didChange = { [weak self] in self?.refreshPanels() }
        volumes.didChange = { [weak self] in self?.refreshPanels() }
        islandPlans.didChange = { [weak self] in self?.refreshPanels() }
        dragging.ejectVolume = { [weak self] volume, panel in
            self?.volumeDock.requestEject(volume, on: panel, keyboard: false)
        }
        dropToPlace.displays = { [weak self] in self?.profiles.displays ?? [] }
        dragging.dropToPlace = dropToPlace
        dropToPlace.start()
        // One shared Shelf: an edit on any display re-renders every dock and the open panel.
        shelf.didChange = { [weak self] in
            self?.scheduleShelfSemanticWarmup()
            self?.shelves.reload()
            self?.refreshPanels()
        }
        capsules.didChange = { [weak self] in
            self?.sessionCapsules.reload()
            self?.refreshPanels()
        }
        catalog.activated = { [weak self] app in
            guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            if app.bundleIdentifier == "com.apple.finder" { self?.trash.refreshAfterFinderActivity() }
            self?.rememberExternal(app)
            self?.occupancy.invalidate()
            self?.windowPeeks.close(returnFocus: false)
            self?.endFocus(restore: false)
            // DEE-155: an app brought forward from anywhere takes its feed entries with it.
            self?.notificationFeedPopover.applicationActivated(app)
            self?.flix.applicationActivated(app)
        }
        profiles.didChange = { [weak self] in
            guard let self else { return }
            if !dragging.committing { dragging.cancel() }
            reconcile(profiles.displays, resetVisibility: false)
        }
        settings.settingsDidChange = { [weak self] in
            if self?.settings.value.showNotificationFeed == true { self?.discovery.markUsed(.notificationFeed) }
            if self?.settings.value.islands.isEnabled == true { self?.discovery.markUsed(.islands) }
            // Same permanent suppression as at start-up: the Radar tip names a shortcut that is now off.
            if self?.settings.value.harborShortcutEnabled == false { self?.discovery.markUsed(.harbor) }
            // Turning grouping off answers the grouped-menu tip; turning it back on does not revive it.
            if self?.settings.value.groupTileMenus == false { self?.discovery.markUsed(.groupedTileMenus) }
            self?.harbor.configureShortcut(enabled: self?.settings.value.harborShortcutEnabled ?? false)
            self?.configureHubGlass()
            self?.configureVolumeReads()
            self?.scheduleShelfSemanticWarmup()
            self?.refreshPanels()
        }
        displayService.didChange = { [weak self] in
            self?.vapor.updateDisplays($0)
            // Harbor's panels and layout belong to the old arrangement, and so does the Hub's anchor.
            self?.harbor.close(raising: nil, outcome: .interrupted, animated: false)
            self?.hub.suspend()
            self?.flix.close(restoreFocus: false, animated: false)
            self?.occupancySuspended = false
            self?.reconcile($0)
        }
        catalog.start()
        trash.start()
        shelf.start()
        volumeDock.start()
        configureVolumeReads()
        volumes.start()
        capsules.start()
        scheduleShelfSemanticWarmup()
        // Before the display service, so its first arrangement reaches the orb.
        vapor.start()
        displayService.start()
        // After the first reconcile, so the macOS Dock is placed away from the real dock.
        systemDockTuck.mainDockEdge = mainDockEdge
        systemDockTuck.start()
        accessibilityObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.hub.accessibilityOptionsDidChange()
                self?.refreshPanels(resetVisibility: true)
            }
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            suspensionObservers.append(NSWorkspace.shared.notificationCenter.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] _ in MainActor.assumeIsolated {
                self?.occupancySuspended = true
                self?.harbor.close(raising: nil, outcome: .interrupted, animated: false)
                self?.hub.suspend()
                self?.flix.close(restoreFocus: false, animated: false)
                self?.occupancy.stop()
                self?.dragging.cancel()
                self?.shelfSemanticWarmup.cancel()
                self?.fusion.suspend()
                self?.timeline.end()
                self?.popovers.closeAll()
                self?.volumeDock.cards.close()
                self?.windowPeeks.dismissFileHandoff()
                self?.windowPeeks.close(returnFocus: false)
                self?.applicationMenus.cancelAllDiscoveries()
                self?.panels.values.forEach { $0.suspendIdleFading() }
            } })
        }
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
                                         .scrollWheel, .leftMouseDown, .rightMouseDown, .otherMouseDown,
                                         .leftMouseUp, .rightMouseUp, .otherMouseUp]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            guard let self else { return }
            updatePointers(eventType: event.type)
            dragging.observe(event)
            appMelt.observePointer(event, dockDragging: dragging.isDragging)
        }) {
            monitors.append(monitor)
        }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: mask.union(.keyDown), handler: { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown, !dragging.isDragging, let id = focusedID, let panel = panels[id], panel.owns(event.window), panel.handleKey(event) { return nil }
            updatePointers(eventType: event.type)
            dragging.observe(event)
            // Local events only dismiss offers; DDock windows are never proximity sources.
            appMelt.observePointer(event, dockDragging: dragging.isDragging)
            return event
        }) { monitors.append(monitor) }
    }

    private func reconcile(_ displays: [DisplaySnapshot], resetVisibility: Bool = true) {
        guard started, !reconciling else { return }
        occupancy.invalidate()
        if resetVisibility {
            dragging.cancel()
        }
        reconciling = true
        defer { reconciling = false }
        let knownProfiles = Set(profiles.document.profiles.keys)
        profiles.synchronize(displays) { catalog.service.defaultFavorites() }
        reportDisplayChange(displays, knownProfiles: knownProfiles)
        enabledDisplays = DisplayPolicy.enabled(displays) { profiles.document.profiles[$0]?.enabled == true }
        let desired = Set(enabledDisplays.map(\.id))
        for id in Array(panels.keys) where !desired.contains(id) {
            filePicker.cancel(for: id)
            folderStacks.close(for: id, returnFocus: false)
            shelves.close(for: id, returnFocus: false)
            volumeDock.cards.close(for: id)
            sessionCapsules.close(for: id, returnFocus: false)
            notificationFeedPopover.close(for: id)
            pluginPanels.close(for: id)
            if focusedID == id { endFocus(restore: true) }
            if timeline.displayID == id { timeline.end() }
            panels.removeValue(forKey: id)?.stop()
        }
        for display in enabledDisplays where panels[display.id] == nil {
            let store = DockStore(displayID: display.id, catalog: catalog, profiles: profiles,
                                  trash: trash, shelf: shelf, volumes: volumes, capsules: capsules, actions: actionTiles,
                                  history: localHistory, islands: islandPlans)
            store.appMelt = appMelt
            store.refresh()
            appMelt.changed = { [weak self] in
                self?.panels.values.forEach { $0.store.refresh(); $0.store.presentationDidChange?() }
            }
            let panel = DockPanelController(store: store, settings: profiles.effectiveSettings(for: display.id))
            panel.interaction.hubTile = hub.tile
            panel.hubRequested = { [weak self] trigger in
                guard let self, let context = hubContext(for: display.id) else { return }
                hub.toggle(trigger: trigger, anchor: context)
            }
            panel.interaction.appMelt = appMelt
            panel.interaction.actionTiles = actionTiles
            panel.interaction.timeline = timeline
            panel.resignedFocus = { [weak self] in
                guard let self else { return }
                if focusedID == display.id, !folderStacks.isKeyboardActive, !shelves.isOpen, !windowPeeks.isKeyboardActive,
                   !sessionCapsules.isOpen, !notificationFeedPopover.isOpen, !pluginPanels.isOpen {
                    endFocus(restore: false)
                }
            }
            panel.exclusiveInteractionBegan = { [weak self] in
                guard let self else { return }
                // Document Peek is part of this drag, so dock feedback must not dismiss it
                // on every native draggingUpdated callback.
                if !dragging.isDragging || !windowPeeks.isFileDragActive {
                    windowPeeks.close(returnFocus: false)
                }
                // A context menu or drag replaces the plain card; a question or refusal stays.
                if volumeDock.cards.isOpen, volumeDock.cards.isShowingInfo { volumeDock.cards.close() }
            }
            panel.timelineRequested = { [weak self] in self?.browseLocalHistory() }
            panel.escape = { [weak self] in
                guard let self else { return }
                if timeline.isActive { timeline.end() }
                else { endFocus(restore: true) }
            }
            store.applicationOpened = { [weak self] in
                self?.windowPeeks.close(returnFocus: false)
                if self?.focusedID == display.id { self?.endFocus(restore: false) }
            }
            store.soapBubblePlay = { [weak panel] itemID in
                panel?.interaction.soapBubbles.play(
                    itemID: itemID,
                    reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                )
            }
            panel.connectDragging(dragging)
            volumeDock.connect(panel) { [weak self] in self?.dragging.isDragging == true }
            panel.interaction.openFiles = { [weak self, weak panel] item in
                guard let self, let panel else { return }
                self.openFiles(for: item, on: panel)
            }
            panel.interaction.openBadgeMemory = { [weak self] item in
                self?.showBadgeMemory(path: DockBadgePath.key(for: item.resolvedURL ?? item.reference.url))
            }
            panel.interaction.applicationMenuSnapshot = { [weak self] item in
                self?.applicationMenus.snapshot(for: item)
                    ?? ApplicationMenuSnapshot(processes: [], windowState: .hidden)
            }
            panel.interaction.beginApplicationWindowDiscovery = { [weak self] item, snapshot, completion in
                self?.applicationMenus.beginDiscovery(for: item, snapshot: snapshot, completion: completion)
            }
            panel.interaction.cancelApplicationWindowDiscovery = { [weak self] sessionID in
                self?.applicationMenus.cancelDiscovery(sessionID)
            }
            panel.interaction.performApplicationMenuAction = { [weak self, weak panel] action, item in
                guard let self, let panel, panels[display.id] === panel else { return }
                // Read before the asynchronous completion, after which the ambient trigger is gone.
                let trigger = Analytics.trigger()
                applicationMenus.perform(action, for: item, outcome: { [weak self, weak panel] outcome in
                    let succeeded = if case .succeeded = outcome { true } else { false }
                    Analytics.track(.appMenuAction(AnalyticsAppMenuAction(action),
                                                   outcome: succeeded ? .succeeded : .failed, trigger: trigger))
                    guard let self, let panel, panels[display.id] === panel else { return }
                    // A skipped command, such as a Stop Running in Background that found nothing
                    // to stop, shows nothing.
                    if let error = outcome.message { panel.store.errorMessage = error }
                    else if succeeded, action.activatesApplication { panel.store.applicationOpened?() }
                })
            }
            // Reading opens the macOS Dock's own menu, which macOS draws unless the Dock is tucked
            // away, so a visible Dock goes without these rows instead of flashing on every click.
            panel.interaction.canReadApplicationDockMenu = { [weak self] item in
                guard let self, systemDockTuck.isTucked else { return false }
                return applicationMenus.snapshot(for: item).isRunning
            }
            panel.interaction.readApplicationDockMenu = { [weak self] item in
                guard let self else { return [] }
                let processes = applicationMenus.snapshot(for: item).processes.map(\.processIdentifier)
                return await systemDockMenus.applicationEntries(applicationURL: item.resolvedURL ?? item.reference.url,
                                                                processes: processes)
            }
            panel.interaction.pressApplicationDockMenuEntry = { [weak self] entry, item in
                guard let reader = self?.systemDockMenus else { return }
                Task { await reader.press(entry, applicationURL: item.resolvedURL ?? item.reference.url) }
            }
            panel.interaction.windowPeekHoverChanged = { [weak self, weak panel] item in
                guard let self, let panel else { return }
                guard !dragging.isDragging else { return }
                windowPeeks.hover(item, on: panel)
            }
            panel.interaction.openWindowPeek = { [weak self, weak panel] item in
                guard let self, let panel else { return }
                windowPeeks.showKeyboard(item, on: panel)
            }
            panel.interaction.openFolder = { [weak self, weak panel] folder, keyboard in
                guard let self, let panel, panels[display.id] === panel else { return }
                folderStacks.show(folder, on: panel, keyboard: keyboard)
            }
            panel.interaction.stageFolderOnShelf = { [weak panel] folder in
                guard let panel, folder.isAvailable else { return }
                let access = FolderResourceAccess(folder.reference)
                guard access.isAvailable else {
                    panel.store.errorMessage = .folderStackUnavailable
                    return
                }
                panel.store.stageOnShelf(DocumentResourceAccess([access.url], retaining: [access]))
            }
            panel.interaction.openFolderInHub = { [weak self, weak panel] folder in
                guard let self, folder.isAvailable else { return }
                let access = FolderResourceAccess(folder.reference)
                guard access.isAvailable else {
                    panel?.store.errorMessage = .folderStackUnavailable
                    return
                }
                // DOKK is not sandboxed; the resolved path stays readable after the bookmark scope ends.
                hub.openFolder(access.url)
                withExtendedLifetime(access) {}
            }
            store.openShelf = { [weak self, weak panel] in
                guard let self, let panel, panels[display.id] === panel else { return }
                shelves.toggle(on: panel, keyboard: panel.store.keyboardFocus)
            }
            store.openSessionCapsules = { [weak self, weak panel] in
                guard let self, let panel, panels[display.id] === panel else { return }
                sessionCapsules.toggle(on: panel)
            }
            store.openSessionCapsule = { [weak self, weak panel] id in
                guard let self, let panel, panels[display.id] === panel else { return }
                sessionCapsules.show(id, on: panel)
            }
            panel.interaction.openSessionCapsules = { [weak self, weak panel] in
                guard let self, let panel, panels[display.id] === panel else { return }
                sessionCapsules.toggle(on: panel)
            }
            panel.interaction.openSessionCapsule = { [weak self, weak panel] id in
                guard let self, let panel, panels[display.id] === panel else { return }
                sessionCapsules.show(id, on: panel)
            }
            panel.interaction.resumeSessionCapsule = { [weak self, weak panel] id in
                guard let self, let panel, panels[display.id] === panel else { return }
                sessionCapsules.resume(id)
            }
            panel.interaction.deleteSessionCapsule = { [weak self, weak panel] id in
                guard let self, let panel, panels[display.id] === panel else { return }
                sessionCapsules.delete(id)
            }
            panel.interaction.openShelf = { [weak self, weak panel] in
                guard let self, let panel, panels[display.id] === panel else { return }
                shelves.toggle(on: panel, keyboard: false)
            }
            panel.interaction.clearShelf = { [weak panel] in panel?.store.clearShelf() }
            store.openNotificationFeed = { [weak self, weak panel] in
                guard let self, let panel, panels[display.id] === panel else { return }
                notificationFeedPopover.toggle(on: panel, keyboard: panel.store.keyboardFocus)
            }
            panel.interaction.openNotificationFeed = { [weak self, weak panel] in
                guard let self, let panel, panels[display.id] === panel else { return }
                notificationFeedPopover.toggle(on: panel, keyboard: false)
            }
            panel.interaction.clearNotificationFeed = { [weak self] in self?.notificationFeedPopover.clearFromTile() }
            connectPlugins(store: store, panel: panel, displayID: display.id)
            store.openHarbor = { [weak self] in Analytics.performing(.keyboard) { self?.harbor.toggle() } }
            store.openFlix = { [weak self] in Analytics.performing(.keyboard) { self?.flix.toggleFromTile(displayID: display.id) } }
            panel.interaction.openFlix = { [weak self] in self?.flix.toggleFromTile(displayID: display.id) }
            panel.interaction.beginFlixDrag = { [weak self] view, event in self?.flix.beginTileDrag(from: view, event: event) }
            panel.interaction.prepareFlixSettings = { [weak self] in self?.settingsFlixRequest = true }
            panel.interaction.openHarbor = { [weak self] in self?.harbor.toggle() }
            panel.interaction.prepareNotificationFeedSettings = { [weak self] in
                self?.settingsNotificationFeedRequest = true
            }
            panel.interaction.canPasteToShelf = { [weak self] in
                self?.shelves.canPaste == true
            }
            panel.interaction.pasteToShelf = { [weak self, weak panel] in
                guard let self, let panel, panels[display.id] === panel else { return }
                shelves.paste(on: panel)
            }
            panel.interaction.beginShelfDrag = { [weak self, weak panel] view, event in
                guard let self, let panel, panels[display.id] === panel else { return }
                shelves.beginTileDrag(from: view, event: event, on: panel)
            }
            panel.interaction.prepareSettings = { [weak self] in
                guard let self else { return }
                settingsDisplayRequest = profiles.displays.count > 1
                    && profiles.displays.contains(where: { $0.id == display.id }) ? display.id : nil
            }
            // Drive order and visibility are app-wide, so there is no display to select.
            panel.interaction.prepareVolumeSettings = { [weak self] in self?.settingsDrivesRequest = true }
            store.copyPin = { [weak self] pin, targetID in
                guard let self, let target = panels[targetID] else { return }
                if !target.store.pins.contains(where: { $0.id == pin.id }) {
                    _ = target.store.insertPins([pin], at: target.store.pins.count)
                }
            }
            panels[display.id] = panel
            if popovers.isOpen { panel.holdPopover(true) }
        }
        dragging.setPanels(panels)
        for (id, panel) in panels {
            panel.store.pinDestinations = enabledDisplays.filter { $0.id != id }.map { DockPinDestination(id: $0.id, name: $0.name) }
        }
        refreshPanels(resetVisibility: resetVisibility)
    }

    /// The Hub's glass tint is app-wide, so the shared settings decide it. Applied again on every
    /// settings change, so an open Hub follows the switch.
    private func configureHubGlass() {
        hub.state.glassTint = settings.value.hubGlassTint
    }

    /// Reads network shares only while the share switch is on. Volume settings are app-wide, so
    /// the shared settings decide for every display. The Drives master switch is left out on
    /// purpose: Manage Drives still lists shares while it is off, and needs them to show as
    /// connected.
    private func configureVolumeReads() {
        volumes.configure(readsShares: settings.value.showNetworkVolumes)
    }

    /// DOKK's resolved edge on the main display, or nil when that display shows no dock.
    private var mainDockEdge: DockEdge? {
        enabledDisplays.first(where: \.isPrimary).map { profiles.effectiveSettings(for: $0.id).edge }
    }

    private func refreshPanels(resetVisibility: Bool = false) {
        guard started else { return }
        systemDockTuck.mainDockEdge = mainDockEdge
        // If the primary dock is disabled, keep the remaining docks complete.
        let satelliteMode = settings.value.secondaryDisplayAppsOnly
            && enabledDisplays.count > 1 && enabledDisplays.contains(where: \.isPrimary)
        badges.configure(enabled: settings.value.showAppBadges && !enabledDisplays.isEmpty)
        notificationFeed.configure(enabled: settings.value.showNotificationFeed && !enabledDisplays.isEmpty)
        notificationFeedPopover.configure(enabled: settings.value.showNotificationFeed && !enabledDisplays.isEmpty)
        if !settings.value.showNotificationFeed { notificationFeedPopover.close() }
        notificationFeedPopover.clearsOnClose = settings.value.notificationFeedClearsOnClose
        occupancy.configure(enabled: satelliteMode && !occupancySuspended)
        for display in enabledDisplays {
            guard let panel = panels[display.id] else { continue }
            panel.interaction.badges = badges
            panel.interaction.notificationFeed = notificationFeed
            panel.interaction.plugins = plugins
            panel.interaction.flix = flix.tile
            panel.store.configureFlix(flix.showsTile)
            panel.interaction.updateAwareness = updateAwareness
            panel.store.configureUpdateTile(updateAwareness?.dockItem)
            panel.store.openUpdate = { [weak self] in self?.openUpdateTile?($0) }
            panel.interaction.openUpdate = { [weak self] in self?.openUpdateTile?($0) }
            panel.store.visibleApplicationIDs = satelliteMode && !display.isPrimary
                ? occupancy.applications?[display.runtimeID] : nil
            panel.store.refresh()
            panel.update(display: display, settings: profiles.effectiveSettings(for: display.id), resetVisibility: resetVisibility)
        }
        folderStacks.reanchor()
        shelves.reanchor()
        volumeDock.cards.refresh()
        sessionCapsules.reanchor()
        notificationFeedPopover.reanchor()
        pluginPanels.reanchor()
        flix.reanchor()
        windowPeeks.refresh()
        hub.refreshAnchor()
        if let id = zonePreview.displayID {
            if let geometry = panels[id]?.geometry { zonePreview.update(geometry) }
            else { zonePreview.stop() }
        }
        catalog.pruneIcons(items: panels.values.flatMap { $0.store.items },
                           folders: panels.values.flatMap { $0.store.folders })
    }
    private func updatePointers(eventType: NSEvent.EventType) {
        let wasOverDock = panels.values.contains { $0.interaction.pointer != nil }
        panels.values.forEach { $0.updatePointer(eventType: eventType) }
        windowPeeks.updatePointer()
        volumeDock.cards.updatePointer()
        if !wasOverDock, panels.values.contains(where: { $0.interaction.pointer != nil }) {
            trash.refreshForDockAttention()
        }
    }

    /// Only connected enabled desktop surfaces have a live zone to outline.
    /// Reports a connected or disconnected display. The first arrangement after launch is the
    /// baseline, and reconciles that leave the set of displays unchanged send nothing.
    private func reportDisplayChange(_ displays: [DisplaySnapshot], knownProfiles: Set<String>) {
        let ids = Set(displays.map(\.id))
        defer { reportedDisplayIDs = ids }
        guard let previous = reportedDisplayIDs, previous != ids else { return }
        let enabled = DisplayPolicy.enabled(displays) { profiles.document.profiles[$0]?.enabled == true }
        Analytics.track(.displaysChanged(
            connected: ids.subtracting(previous).count, disconnected: previous.subtracting(ids).count,
            newProfileCount: Set(profiles.document.profiles.keys).subtracting(knownProfiles).count,
            displayCount: displays.count,
            externalDisplayCount: displays.count { CGDisplayIsBuiltin($0.runtimeID) == 0 },
            dockCount: enabled.count))
        Analytics.shared.contextDidChange()
    }

    func showZone(for id: String) {
        guard let geometry = panels[id]?.geometry else { return }
        zonePreview.show(displayID: id, geometry: geometry)
    }
    /// Explicit picker activation captures focus before AppKit resigns the dock's key panel.
    private func openFiles(for item: DockItem, on panel: DockPanelController, routeThroughPeek: Bool = false) {
        guard item.isAvailable, panels[panel.store.displayID] === panel else { return }
        windowPeeks.close(returnFocus: false)
        let id = panel.store.displayID
        let selection = panel.store.keyboardFocus ? panel.store.selectedTarget : nil
        let previous = previousApplication ?? lastExternalApplication
        filePicker.show(reference: item.reference, displayID: id,
            hold: { [weak panel] in panel?.holdFilePicker($0) },
            submit: { [weak self, weak panel] documents, reference in
                guard let self, let panel, panels[id] === panel else { return }
                if routeThroughPeek {
                    guard documents.urls.count <= WindowFileHandoffController.maximumFiles else {
                        panel.store.errorMessage = .fileRouteInvalid
                        return
                    }
                    windowPeeks.showKeyboard(item, on: panel, documents: documents)
                } else { panel.store.openDocuments(documents, with: reference, source: .picker) }
            },
            cancelled: { [weak self, weak panel] in
                if !routeThroughPeek {
                    Analytics.track(.documentsOpened(.picker, fileCount: 0, fileType: nil, outcome: .canceled))
                }
                guard let self, let panel, self.panels[id] === panel, NSApp.isActive else { return }
                if let selection {
                    self.endFocus(restore: false)
                    self.previousApplication = previous
                    self.focusedID = id
                    panel.store.selectedTarget = panel.store.entries.contains { $0.target == selection }
                        ? selection : panel.store.entries.first?.target
                    panel.focus()
                } else if let previous, !previous.isTerminated {
                    previous.activate(options: [])
                }
            })
    }

    private func rememberExternal(_ app: NSRunningApplication?) {
        if let app, app.processIdentifier != ProcessInfo.processInfo.processIdentifier { lastExternalApplication = app }
    }

    private func scheduleShelfSemanticWarmup() {
        shelfSemanticWarmup.schedule(
            enabled: settings.value.showShelf && shelf.sort == .smart && shelf.items.count >= 4
        )
    }

    /// The dock state for one display, or nil when that display hosts no dock.
    func dockStore(for displayID: String) -> DockStore? { panels[displayID]?.store }

    /// Where an App Health prompt about `bundleID` attaches, in AppKit screen coordinates.
    ///
    /// Falls back in order: the app's tile on a fully shown dock (primary display first), the primary display's
    /// dock surface if that dock is fully shown (any shown dock otherwise), then the main screen's lower-right
    /// corner. An auto-hidden or hiding dock never anchors a prompt, since it would point at nothing visible.
    /// Nil only when there is no screen at all.
    func appHealthAnchor(forBundleID bundleID: String) -> AppHealthAnchor? {
        let primaryID = enabledDisplays.first(where: \.isPrimary)?.id
        let shown = panels.filter { $0.value.isFullyShown }
            .sorted { lhs, rhs in lhs.key == primaryID ? true : rhs.key == primaryID ? false : lhs.key < rhs.key }
            .map(\.value)
        for panel in shown {
            // Tile keys are `ApplicationReference.id`, the bundle identifier for any running app.
            // A tile scrolled out of an overflowing dock keeps a frame outside the surface; skip it.
            guard let anchor = panel.popoverAnchor(for: .app(bundleID)), !anchor.icon.isNull, !anchor.icon.isEmpty,
                  panel.surfaceAnchor().map({ $0.icon.intersects(anchor.icon) }) ?? true else { continue }
            return AppHealthAnchor(kind: .tile, rect: anchor.icon, edge: anchor.edge, visibleFrame: anchor.visibleFrame)
        }
        if let anchor = shown.lazy.compactMap({ $0.surfaceAnchor() }).first {
            return AppHealthAnchor(kind: .dock, rect: anchor.icon, edge: anchor.edge, visibleFrame: anchor.visibleFrame)
        }
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return nil }
        return AppHealthAnchor.screen(visibleFrame: screen.visibleFrame)
    }

    /// Opens or closes Harbor from the menu.
    func showHarbor() { harbor.toggle() }

    /// Wires Harbor to the docks it covers and registers its shortcut.
    private func configureHarbor() {
        harbor.displays = { [weak self] in self?.profiles.displays ?? [] }
        harbor.stripOrder = { [weak self] id in
            self?.panels[id]?.store.entries.compactMap { slot in
                slot.item.flatMap { $0.isRunning ? $0.reference.id : nil }
            } ?? []
        }
        harbor.dockEdge = { [weak self] id in self?.profiles.effectiveSettings(for: id).edge ?? .bottom }
        harbor.dockSeed = { [weak self] id, screenFrame in self?.panels[id]?.harborSeed(in: screenFrame) }
        harbor.showsAppNames = { [weak self] in self?.settings.value.harborShowsAppNames ?? false }
        harbor.willOpen = { [weak self] in
            guard let self else { return }
            hub.dismissAnchored()
            popovers.closeAll()
            windowPeeks.close(returnFocus: false)
            volumeDock.cards.close()
            timeline.end()
            endFocus(restore: false)
        }
        harbor.previousApplication = { [weak self] in self?.lastExternalApplication }
        harbor.prepareSettingsRoute = { [weak self] in self?.settingsHarborRequest = true }
        harbor.didOpen = { [weak self] in self?.discovery.markUsed(.harbor) }
        harbor.configureShortcut(enabled: settings.value.harborShortcutEnabled)
    }

    func focusDock() {
        guard let id = DisplayPolicy.focusTarget(displays: enabledDisplays, pointer: NSEvent.mouseLocation), let panel = panels[id] else { return }
        hub.dismissAnchored()
        endFocus(restore: false)
        previousApplication = lastExternalApplication
        focusedID = id
        Analytics.track(.focusDockEntered(trigger: .menu))
        panel.focus()
    }

    var canBrowseLocalHistory: Bool { canFocus }

    /// Reveals the dock under the pointer and treats its chrome as a local-history time axis.
    func browseLocalHistory() {
        guard let id = DisplayPolicy.focusTarget(displays: enabledDisplays, pointer: NSEvent.mouseLocation),
              panels[id] != nil else { return }
        if timeline.isActive(on: id) {
            timeline.end()
            return
        }
        hub.dismissAnchored()
        popovers.closeAll()
        windowPeeks.close(returnFocus: false)
        endFocus(restore: false)
        previousApplication = lastExternalApplication
        focusedID = id
        let pins = panels[id]?.store.persistedPins ?? []
        Analytics.track(.toolOpened(.localHistory, trigger: Analytics.trigger()))
        timeline.begin(on: id, currentPins: pins, archive: localHistory.pinArchive)
        panels[id]?.refreshLayout()
        panels[id]?.focus()
    }

    /// Called only from a badge click, menu/keyboard command or Settings.
    func showBadgeMemory(path: String? = nil) {
        popovers.closeAll()
        windowPeeks.close(returnFocus: false)
        endFocus(restore: false)
        Analytics.track(.toolOpened(.badgeMemory, trigger: Analytics.trigger()))
        badgeMemoryWindow.show(path: path, returningTo: lastExternalApplication)
    }

    /// The Discovery callout's Turn On, which is the person's explicit opt-in.
    ///
    /// Nothing prompts from here. When Accessibility access is missing, or the settings could not be
    /// saved, Settings opens on the feed's page, where the Enable button asks macOS for access.
    /// Turns Robi on. Without Accessibility Robi cannot show itself, so Settings opens on its page.
    private func enableRobiFromDiscovery() -> DiscoveryProposal.FollowUp {
        robi.store.settings.isEnabled = true
        guard !AXIsProcessTrusted() else { return .none }
        settingsRobiRequest = true
        return .openSettings
    }

    private func enableNotificationFeedFromDiscovery() -> DiscoveryProposal.FollowUp {
        settings.update(\.showNotificationFeed, to: true)
        guard !settings.value.showNotificationFeed || !AXIsProcessTrusted() else { return .none }
        settingsNotificationFeedRequest = true
        return .openSettings
    }

    /// Reopens the uninstall sheet that was waiting for DOKK to relaunch with Full Disk Access.
    ///
    /// Waits a moment so the docks exist and the Hub can anchor to one.
    private func restorePendingUninstall() {
        guard let url = AppUninstallRelaunch.takePending() else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard let self else { return }
            hub.open(tab: .apps, trigger: .uninstallRelaunch)
            // The sheet checks data against the other installed apps, which the Apps tab loads on open.
            for _ in 0..<30 where hub.apps.launcher.library.isLoading || hub.apps.launcher.library.applications.isEmpty {
                try? await Task.sleep(for: .milliseconds(100))
            }
            hub.apps.uninstaller.begin(appAt: url)
        }
    }

    /// Wires the Hub to the docks and the launcher behind its Apps tab.
    ///
    /// The launcher used to belong to each dock; the Hub has one for the whole app, so the hooks
    /// that need a dock resolve the display the Hub opened on, falling back to the pointer's.
    private func configureHub() {
        configureHubGlass()
        // The Lookout status chip opens Lookout's section; the view that calls this opens the window itself.
        hub.files.onOpenLookoutSettings = { [weak self] in self?.settingsLookoutRequest = true }
        let launcher = hub.apps.launcher
        launcher.fileActions.configure(destinations: fileDestinations, actions: actionTiles, catalog: catalog)
        configureLauncherSearch(launcher)
        launcher.createCapsule = { [weak self] application in
            guard let self, let panel = hubPanel() else { return }
            hub.dismissAfterAction()
            sessionCapsules.beginFromApplication(application, on: panel)
        }
        // Pins live per display; uninstalling counts and removes them on every dock.
        hub.apps.uninstaller.pinnedDisplayCount = { [weak self] id in
            self?.panels.values.filter { $0.store.pins.contains { $0.id == id } }.count ?? 0
        }
        hub.apps.uninstaller.unpinEverywhere = { [weak self] id in
            guard let self else { return }
            for panel in panels.values where panel.store.pins.contains(where: { $0.id == id }) {
                _ = panel.store.removePin(id)
            }
        }
        launcher.openTool = { [weak self] tool in
            guard let self else { return }
            hub.dismissAfterAction()
            switch tool {
            case .localHistory: browseLocalHistory()
            case .fusion: showFusion()
            // Needs a SwiftUI openWindow action, so the launcher view opens it directly.
            case .systemSettingsClone: break
            }
        }
        hub.resolveContext = { [weak self] id in self?.hubContext(for: id) }
        hub.willOpen = { [weak self] in
            guard let self else { return nil }
            // Read before ending Focus Dock, which forgets the app it would have restored.
            let previous = previousApplication ?? lastExternalApplication
            popovers.closeAll()
            windowPeeks.close(returnFocus: false)
            volumeDock.cards.close()
            timeline.end()
            endFocus(restore: false)
            return previous
        }
        hub.isTileClick = { [weak self] event in
            guard let self else { return false }
            let point = NSEvent.mouseLocation
            return panels.values.contains { $0.owns(event.window) && $0.launcherTarget(at: point) }
        }
        hub.holdDock = { [weak self] id, held in self?.panels[id]?.holdHub(held) }
        folderStacks.openInHub = { [weak self] url in self?.hub.openFolder(url) }
        volumeDock.openInHub = { [weak self] url in self?.hub.openFolder(url) }
    }

    /// Where the Hub opens for `displayID`, or for the display under the pointer when nil.
    private func hubContext(for displayID: String?) -> HubOpenContext? {
        let id = displayID ?? DisplayPolicy.focusTarget(displays: enabledDisplays, pointer: NSEvent.mouseLocation)
        guard let id, let panel = panels[id], let anchor = panel.hubAnchor() else { return nil }
        let foreground = (previousApplication ?? lastExternalApplication)?.bundleIdentifier
        let apps = panel.hubAppsContext(appVisibility: profiles.effectiveSettings(for: id).appVisibility,
                                        foregroundBundleIdentifier: foreground)
        return HubOpenContext(displayID: id, anchor: anchor, apps: apps)
    }

    /// The dock the Hub belongs to: the display it opened on, else the one under the pointer.
    private func hubPanel() -> DockPanelController? {
        if let id = hub.openDisplayID, let panel = panels[id] { return panel }
        return DisplayPolicy.focusTarget(displays: enabledDisplays, pointer: NSEvent.mouseLocation).flatMap { panels[$0] }
    }

    /// Shared search borrows stored metadata; native actions stay with the same owners as the dock tiles.
    private func configureLauncherSearch(_ launcher: LauncherState) {
        let search = launcher.search
        search.shelf = shelf; search.capsules = capsules; search.actions = actionTiles
        search.dispatch = { [weak self, weak launcher] result, reveal in
            guard let self, let launcher else { return }
            let search = launcher.search
            switch result.id {
            case .application(let id):
                guard let app = launcher.library.applications.first(where: { $0.id == id }) else {
                    search.actionError = String(localized: .unifiedStale); return
                }
                if reveal { launcher.showInFinder(app) } else { launcher.open(app) }
            case .window:
                guard let source = result.window else { return }
                search.activateWindow(source) { [weak launcher] in launcher?.didOpen?() }
            case .capsule(let id):
                guard capsules.capsules.contains(where: { $0.id == id }) else {
                    search.actionError = String(localized: .unifiedStale); return
                }
                guard let panel = hubPanel() else { return }
                hub.dismissAfterAction()
                sessionCapsules.show(id, on: panel, anchor: .launcher)
            case .shelf(let id):
                search.performOwnedAction({ [shelves] completion in
                    shelves.openReference(id, reveal: reveal, completion: completion)
                }, completion: { [weak launcher] in launcher?.didOpen?() })
            case .shortcut(let id):
                guard actionTiles.run(id, source: .launcher) else {
                    search.actionError = String(localized: .unifiedShortcutUnavailable); return
                }
                // Keep completion or failure visible. The action owner enforces one run per UUID.
            }
        }
    }

    private func endFocus(restore: Bool) {
        guard let id = focusedID else { return }
        focusedID = nil // Clear before resignKey can call back into the coordinator.
        let previous = previousApplication
        previousApplication = nil
        panels[id]?.endFocus()
        if restore, let previous, !previous.isTerminated { previous.activate(options: []) }
    }

    func showFusion() {
        Analytics.track(.toolOpened(.fusion, trigger: Analytics.trigger()))
        fusion.show()
    }

    func stop() {
        hub.stop()
        systemDockTuck.stop()
        discovery.stop()
        guard started else { return }
        started = false
        occupancy.stop()
        occupancy.changed = nil
        endFocus(restore: true)
        timeline.onEnd = nil
        timeline.end()
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors.removeAll()
        zonePreview.stop()
        displayIndicator.stop()
        settingsDisplayRequest = nil
        settingsFeaturesRequest = false
        settingsDrivesRequest = false
        settingsNotificationFeedRequest = false
        settingsHarborRequest = false
        settingsLookoutRequest = false
        settingsRobiRequest = false
        settingsPluginsRequest = false
        settingsFlixRequest = false
        flix.stop()
        hub.files.onOpenLookoutSettings = {}
        harbor.stop()
        filePicker.stop()
        dragging.stop()
        dragging.dropToPlace = nil
        dropToPlace.stop()
        folderStacks.stop()
        shelves.stop()
        actionTiles.stop()
        appMelt.stop()
        fusion.stop()
        sessionCapsules.stop()
        notificationFeedPopover.stop()
        pluginPanels.stop()
        plugins.stop()
        shelfSemanticWarmup.stop()
        popovers.stop()
        shelf.stop()
        capsules.stop()
        windowPeeks.stop()
        applicationMenus.stop()
        if let accessibilityObserver { NSWorkspace.shared.notificationCenter.removeObserver(accessibilityObserver) }
        accessibilityObserver = nil
        suspensionObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        suspensionObservers.removeAll()
        displayService.stop()
        profiles.didChange = nil
        settings.settingsDidChange = nil
        panels.values.forEach { $0.stop() }
        panels.removeAll()
        enabledDisplays = []
        badges.stop()
        notificationFeed.stop()
        robi.stop()
        vapor.stop()
        badgeMemoryWindow.stop()
        catalog.stop()
        volumeDock.stop()
        volumes.stop()
        trash.stop()
        updateAwareness = nil
    }
}

// MARK: - Flix Files

extension DockCoordinator {
    /// Connects Flix Files to the docks, the other popovers, the Shelf, and Settings, then starts it.
    fileprivate func configureFlix() {
        // Another popover opening means a click elsewhere in the dock.
        popovers.register(.flix) { [weak self] in self?.flix.close(restoreFocus: false, reason: .clickedAway) }
        flix.tileAnchor = { [weak self] displayID in
            guard let self else { return nil }
            let id = displayID ?? DisplayPolicy.focusTarget(displays: enabledDisplays, pointer: NSEvent.mouseLocation)
            guard let id, let panel = panels[id], let anchor = panel.popoverAnchor(for: .flix),
                  !anchor.icon.isNull, !anchor.icon.isEmpty else { return nil }
            return (anchor, id)
        }
        flix.willOpen = { [weak self] _ in
            guard let self else { return }
            popovers.prepareToOpen(.flix)
            hub.dismissAnchored()
            windowPeeks.close(returnFocus: false)
            volumeDock.cards.close()
            timeline.end()
            endFocus(restore: false)
        }
        // Only a panel anchored to a tile holds the docks revealed, as the other popovers do.
        flix.openChanged = { [weak self] open, displayID in
            guard let self, displayID != nil else { return }
            if open { popovers.didOpen(.flix) } else { popovers.didClose(.flix) }
        }
        flix.previousApplication = { [weak self] in self?.lastExternalApplication }
        flix.sendToShelf = { [weak self] urls in
            guard let self else { return false }
            return (try? shelf.add(urls)) != nil
        }
        flix.tileVisibilityChanged = { [weak self] in self?.refreshPanels() }
        flix.prepareSettings = { [weak self] in self?.settingsFlixRequest = true }
        flix.didOpen = { [weak self] in self?.discovery.markUsed(.flix) }
        dragging.keepInFlix = { [weak self] urls in self?.flix.keepDroppedFiles(urls) }
        dragging.flixDropLanded = { [weak self] target in self?.flix.dockReceivedDrop(target) }
        // Phase B2's intelligence: Lookout for meaning, Robi's settings and key for Ask Robi.
        flix.installSmartProviders(lookout: hub.lookout, robi: robi.store)
        flix.start()
    }
}

// MARK: - Plugins

extension DockCoordinator {
    /// Starts plugin discovery and connects the plugin panel to the docks and Settings.
    fileprivate func configurePlugins() {
        plugins.dockItemsChanged = { [weak self] in self?.refreshPanels() }
        plugins.closePanel = { [weak self] id in self?.pluginPanels.close(pluginID: id) }
        plugins.isPanelOpen = { [weak self] id in self?.pluginPanels.isOpen(id) ?? false }
        pluginPanels.prepareSettings = { [weak self] in self?.settingsPluginsRequest = true }
        pluginPanels.keyboardDismissed = { [weak self] displayID in
            guard let self, focusedID == displayID else { return }
            endFocus(restore: false)
        }
        plugins.start()
    }

    /// Gives one display's dock its plugin tiles and the commands behind them.
    fileprivate func connectPlugins(store: DockStore, panel: DockPanelController, displayID: String) {
        store.plugins = plugins
        store.openPlugin = { [weak self, weak panel] id in
            guard let self, let panel, panels[displayID] === panel else { return }
            Analytics.performing(.keyboard) { self.pluginPanels.activate(id, on: panel, keyboard: panel.store.keyboardFocus) }
        }
        panel.interaction.openPlugin = { [weak self, weak panel] id in
            guard let self, let panel, panels[displayID] === panel else { return }
            pluginPanels.activate(id, on: panel, keyboard: false)
        }
        panel.interaction.togglePluginPanel = { [weak self, weak panel] id in
            guard let self, let panel, panels[displayID] === panel else { return }
            pluginPanels.toggle(id, on: panel, keyboard: false)
        }
        panel.interaction.isPluginPanelOpen = { [weak self, weak panel] id in
            guard let self, let panel else { return false }
            return pluginPanels.isOpen(id, on: panel)
        }
        panel.interaction.preparePluginSettings = { [weak self] in self?.settingsPluginsRequest = true }
    }
}
