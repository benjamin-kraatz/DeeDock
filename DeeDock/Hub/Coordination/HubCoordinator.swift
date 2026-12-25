import AppKit
import SwiftUI

/// The dock the Hub opens from: the display's identity, where its dock and DOKK tile are, and the
/// per-display inputs the Apps tab needs.
struct HubOpenContext {
    /// Stable display identity, never a screen-array index.
    let displayID: String
    let anchor: HubAnchor
    let apps: HubAppsDisplayContext
}

/// The one DOKK Hub for the whole app: its three tab models, its window, what it remembers, and
/// every way into it (tile, Focus Dock, file drop, Open in Hub).
///
/// Only one Hub exists, and it is always a window. It opens above the dock whose tile, Focus Dock,
/// or drop opened it, or wherever the person last left it from that dock, and stays open until it
/// is closed. The dock coordinator owns this object for the app's lifetime and supplies
/// ``resolveContext`` and the other hooks.
///
/// Tab models hear about visibility only from here: ``HubTabModel/hubTabDidAppear(shell:)`` when a
/// tab becomes visible in an open Hub (on open or switch) and ``HubTabModel/hubTabDidDisappear(_:)``
/// when it is hidden or the Hub closes. Calls always come in pairs.
@MainActor @Observable
final class HubCoordinator {
    let state: HubShellState
    let tile = HubTileState()
    let apps: HubAppsModel
    let windows: HubWindowsModel
    let files: HubFilesModel
    /// Lookout, the Files tab's content search. One engine for the app's lifetime; the dock coordinator starts it
    /// with the other services and `stop()` ends it.
    let lookout: LookoutEngine
    /// Lookout's onboarding, shown over the Hub, and its model download.
    let lookoutSetup: LookoutSetupCoordinator
    /// What Lookout's Settings section shows and does.
    let lookoutSettings: LookoutSettingsModel
    /// Lookout's Clipboard: what the person copies, kept on this Mac for the Lookout panel. It shares Lookout's query
    /// encoder; the dock coordinator starts it with Lookout and `stop()` ends it.
    let clipboard: LookoutClipboard
    /// The Lookout panel (its shortcut, ⌥⇧⌘L by default, or the menu bar menu): clips and files from any app. It
    /// searches on its own, never through the Files tab; the dock coordinator starts it with Clipboard and `stop()`
    /// ends it.
    let lookoutPanel: LookoutPanelCoordinator

    /// Returns the dock to open from for a display, or for the display under the pointer when nil.
    @ObservationIgnored var resolveContext: ((String?) -> HubOpenContext?)?
    /// Returns every connected display, with or without a dock, to place the window.
    @ObservationIgnored var displays: () -> [HubDisplay] = { [] }
    /// Runs before the Hub opens, so the dock can close popovers, Window Peek, and Focus Dock.
    @ObservationIgnored var willOpen: (() -> Void)?
    /// Returns the last active app other than DOKK. It becomes active again when the person closes
    /// the Hub.
    @ObservationIgnored var lastExternalApplication: (() -> NSRunningApplication?)?

    @ObservationIgnored private var panel: HubPanelController?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var preferences: HubShellPreferences
    /// The display whose dock the Hub opened from, while it is open.
    @ObservationIgnored private var displayID: String?
    /// The tab whose model has been told it appeared, so appear and disappear always pair up.
    @ObservationIgnored private var visibleTab: HubTab?

    /// - Parameters:
    ///   - launcher: The app-wide launcher state, already wired by the owner (search dispatch,
    ///     file actions, suggestions, capsules, tools).
    ///   - lookout: The Lookout engine; nil makes the live one (inert under the test host and in previews).
    init(launcher: LauncherState, defaults: UserDefaults = .standard,
         lookout: LookoutEngine? = nil) {
        self.defaults = defaults
        let preferences = HubShellPreferences.load(from: defaults)
        self.preferences = preferences
        state = HubShellState(tab: preferences.lastTab)
        apps = HubAppsModel(launcher: launcher)
        windows = HubWindowsModel()
        let lookout = lookout ?? LookoutEngine.live()
        self.lookout = lookout
        files = HubFilesModel(defaults: defaults, lookout: lookout)
        lookoutSetup = .live(engine: lookout)
        lookoutSettings = .live(engine: lookout, setup: lookoutSetup)
        let clipboard = LookoutClipboard.live(engine: lookout)
        self.clipboard = clipboard
        lookout.onModelArrived = { [weak clipboard] in clipboard?.modelDidArrive() }
        lookoutPanel = LookoutPanelCoordinator(clipboard: clipboard, engine: lookout)
        let files = files
        tile.transferProgress = { [weak files] in files?.transferProgress }
        let panel = HubPanelController(state: state, content: HubCoordinatorView(hub: self))
        self.panel = panel
        panel.keyDown = { [weak self] in self?.handleKeyDown($0) ?? false }
        panel.closeRequested = { [weak self] in self?.close(restoreFocus: true) }
        panel.focusChanged = { [weak self] in self?.tile.setFocused($0) }
        panel.frameChanged = { [weak self] in self?.rememberFrame($0) }
        configureLookout()
    }

    /// Connects Lookout's onboarding to the Hub: the Files tab's "Set up" leads into it, the card gives
    /// keyboard focus back after the folder picker or a macOS prompt, and the download's progress reaches the Files
    /// tab's card and chip.
    private func configureLookout() {
        let setup = lookoutSetup
        let files = files
        files.onSetUpLookout = { [weak self] in self?.presentLookoutSetup() }
        setup.refocusHub = { [weak self] in
            guard let self, isOpen, let window = panel?.window, !window.isKeyWindow else { return }
            window.makeKey()
        }
        setup.focusSearch = { [weak self] in self?.focusSearchField() }
        setup.downloader.onProgress = { [weak files] in files?.lookoutDownloadProgress = $0 }
        lookoutSettings.presentSetup = { [weak self] in self?.presentLookoutSetup() }
        lookoutPanel.presentLookoutSetup = { [weak self] in self?.presentLookoutSetup() }
        // A file dropped on the DOKK tile: the Apps tab's file actions offer Find Similar when Lookout can search
        // with it, and it searches in the Files tab.
        apps.launcher.fileActions.similar = LauncherFileSimilar(
            isAvailable: { [weak files] url in await files?.canFindSimilar(fileAt: url) ?? false },
            run: { [weak self] url in self?.findSimilarFromFileActions(url) })
    }

    /// Find Similar in the Apps tab's file actions: the batch is done with, and the Files tab searches with the file
    /// (its stored vector when the index holds it, else the picture read).
    private func findSimilarFromFileActions(_ url: URL) {
        apps.launcher.fileActions.clear()
        selectTab(.files, via: nil)
        files.findSimilar(fileAt: url, via: .hubTile)
    }

    /// Opens Lookout's onboarding over the Files tab, opening the Hub first when it's closed (Settings asks this way).
    func presentLookoutSetup() {
        if !isOpen || state.tab != .files { open(tab: .files, trigger: .lookoutSetup) }
        guard isOpen else { return }
        lookoutSetup.present()
        // The header's search field sits under the card; typing must not reach it.
        focusContent()
    }

    /// True while the Hub is on screen.
    var isOpen: Bool { panel?.isVisible == true }

    /// The display whose dock the open Hub came from, or nil while closed.
    var openDisplayID: String? { isOpen ? displayID : nil }

    // MARK: - Entry points

    /// A DOKK tile click or Focus Dock's Return on the tile.
    ///
    /// Opens the Hub from `context`'s dock on the last tab. While it is open, a click on its own
    /// dock's tile, or on the tile of the display it is on, closes it when it has keyboard focus and
    /// nothing covers it, and otherwise brings it forward: from behind other windows, another Space, or the Dock. A click
    /// on any other display's tile moves it there.
    func toggle(trigger: AnalyticsHubTrigger, context: HubOpenContext) {
        guard isOpen, let panel else {
            open(context: context, tab: preferences.lastTab, trigger: trigger)
            return
        }
        let shownOn = HubGeometry.display(showing: panel.window.frame, in: displays())?.id
        if context.displayID != displayID, context.displayID != shownOn {
            // The search text survives the hand-off.
            close(restoreFocus: false, animated: false, clearsSearch: false)
            open(context: context, tab: state.tab, trigger: trigger)
        } else if panel.window.isKeyWindow, !panel.isCovered {
            close(restoreFocus: true)
        } else {
            bringForward()
        }
    }

    /// Opens on `tab` from the dock on the display under the pointer, or brings the open Hub forward
    /// on that tab.
    func open(tab: HubTab, trigger: AnalyticsHubTrigger) {
        if isOpen {
            selectTab(tab, via: nil)
            bringForward()
            return
        }
        guard let context = resolveContext?(nil) else { return }
        open(context: context, tab: tab, trigger: trigger)
    }

    /// Open in Hub from a folder stack, the Downloads stack, or a drive: shows `url` in Files.
    func openFolder(_ url: URL) {
        open(tab: .files, trigger: .openFolder)
        files.open(folder: url)
    }

    /// Files dropped on a DOKK tile or handed over from the Shelf: Apps tab, file-action mode.
    ///
    /// - Parameter context: The display whose tile received the drop; nil uses the pointer's.
    func adoptFiles(_ adoption: LauncherFileAdoption, on context: HubOpenContext? = nil) {
        if !isOpen, let context {
            open(context: context, tab: .apps, trigger: .fileDrop)
        } else {
            open(tab: .apps, trigger: .fileDrop)
        }
        apps.adoptFiles(adoption)
    }

    /// Closes the Hub without reactivating another app.
    func close() { close(restoreFocus: false) }

    /// The workspace's accessibility display options changed. An open Hub picks them up at once;
    /// a closed one reads them again when it opens.
    func accessibilityOptionsDidChange() {
        guard isOpen else { return }
        panel?.readAccessibilityOptions()
    }

    /// Ends the Hub for app teardown. Cancels running copies and moves so their partial
    /// destination items are removed before the process exits.
    func stop() {
        lookoutSetup.downloader.cancel()
        lookout.onModelArrived = nil
        lookoutPanel.stop()
        clipboard.stop()
        lookout.stop()
        files.transfers.cancelAllForTermination()
        if isOpen { close(restoreFocus: false, animated: false) }
        panel?.stop()
        panel = nil
        resolveContext = nil; willOpen = nil; lastExternalApplication = nil
    }

    // MARK: - Open and close

    private func open(context: HubOpenContext, tab: HubTab, trigger: AnalyticsHubTrigger) {
        guard let panel, !isOpen else { return }
        willOpen?()
        displayID = context.displayID
        apps.present(on: context.apps)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { state.select(tab) }
        let remembered = preferences.placements[context.displayID]
            .flatMap { HubGeometry.frame(for: $0, displays: displays()) }
        let frame = remembered ?? HubGeometry.defaultFrame(anchor: context.anchor)
        state.isMoved = remembered != nil
        aimTransition(at: context.anchor, from: frame)
        panel.show(at: frame)
        tile.setOpen(true)
        tile.setFocused(panel.window.isKeyWindow)
        showVisibleTab()
        focusForCurrentTab()
        Analytics.track(.hubOpened(trigger: trigger, tab: state.tab))
    }

    /// - Parameters:
    ///   - restoreFocus: Reactivates the app the person last used, unless they already moved on.
    ///   - animated: False skips the close animation, for hand-offs and teardown.
    ///   - clearsSearch: Empties every tab's search text. True for every real close; only moving the
    ///     Hub to another display keeps it.
    private func close(restoreFocus: Bool, animated: Bool = true, clearsSearch: Bool = true) {
        guard let panel, isOpen else { return }
        lookoutSetup.hubDidClose()
        hideVisibleTab(.closed)
        // Cleared after the visible tab hid, so Files leaves search mode without reactivating its
        // panes and Apps ends its session before its query resets.
        if clearsSearch { clearSearchText() }
        panel.flushFrameReport()
        preferences.lastTab = state.tab
        savePreferences()
        if animated, let context = displayID.flatMap({ resolveContext?($0) }) {
            aimTransition(at: context.anchor, from: panel.window.frame)
        }
        tile.setOpen(false)
        displayID = nil
        if animated { panel.close() } else { panel.closeImmediately() }
        if restoreFocus, NSApp.isActive, let previous = lastExternalApplication?(), !previous.isTerminated {
            previous.activate(options: [])
        }
    }

    /// Makes the open and close transitions grow from and shrink toward the DOKK tile.
    private func aimTransition(at anchor: HubAnchor, from frame: CGRect) {
        state.dockEdge = anchor.edge
        state.transitionOrigin = HubGeometry.origin(of: anchor.tile, in: frame)
    }

    /// Search text does not survive closing: Apps (via `LauncherState`), Windows, and Files all
    /// start empty next time. Files returns from search results to its panes.
    private func clearSearchText() {
        for tab in HubTab.allCases {
            let tabModel = model(for: tab)
            // A token (Files' picture) is search text too: it goes with the words.
            if tabModel.searchExtras?.searchToken != nil { tabModel.searchExtras?.clearSearchWithToken() }
            if !tabModel.query.isEmpty { tabModel.query = "" }
        }
    }

    /// Brings the open Hub to the front with keyboard focus, and pulses its tile.
    private func bringForward() {
        panel?.bringToFront()
        tile.playPulse()
    }

    // MARK: - Tabs

    /// Switches tabs, telling the old model it disappeared and the new one it appeared.
    ///
    /// - Parameter via: How the person switched, for analytics; nil for a switch a tab requested.
    func selectTab(_ tab: HubTab, via: AnalyticsHubTabSwitch?) {
        guard tab != state.tab else { return }
        hideVisibleTab(.switchedTab)
        withAnimation(state.reduceMotion ? nil : HubStyle.motion) { state.select(tab) }
        if isOpen { showVisibleTab() }
        preferences.lastTab = tab
        savePreferences()
        focusForCurrentTab()
        if let via { Analytics.track(.hubTabSelected(tab, via: via)) }
    }

    /// The model behind `tab`.
    func model(for tab: HubTab) -> any HubTabModel {
        switch tab {
        case .apps: apps
        case .windows: windows
        case .files: files
        }
    }

    private func showVisibleTab() {
        guard visibleTab == nil else { return }
        visibleTab = state.tab
        model(for: state.tab).hubTabDidAppear(shell: self)
    }

    private func hideVisibleTab(_ exit: HubTabExit) {
        guard let tab = visibleTab else { return }
        visibleTab = nil
        model(for: tab).hubTabDidDisappear(exit)
    }

    /// Files opens with focus in its listing, the other tabs in the search field, as in the mockup.
    private func focusForCurrentTab() {
        if state.tab == .files { state.requestContentFocus() } else { state.requestSearchFocus() }
    }

    // MARK: - Window place

    /// The person moved or resized the window: it opens there from now on.
    private func rememberFrame(_ frame: CGRect) {
        guard let displayID, let display = HubGeometry.display(showing: frame, in: displays()) else { return }
        preferences.remember(frame, on: display, openedFrom: displayID)
        savePreferences()
        state.isMoved = true
    }

    /// The header's dock button: glides the window back to its default place and size above the dock
    /// it opened from, and forgets where it was.
    func moveToDock() {
        guard let panel, isOpen, let displayID, let context = resolveContext?(displayID) else { return }
        preferences.forgetPlacement(for: displayID)
        savePreferences()
        state.isMoved = false
        panel.move(to: HubGeometry.defaultFrame(anchor: context.anchor))
    }

    // MARK: - Keyboard

    /// Offers the event to the visible tab first, then handles ⌘1–⌘3, ⌘F, ⌘W, and Escape.
    private func handleKeyDown(_ event: NSEvent) -> Bool {
        let editor = panel?.window.firstResponder as? NSTextView
        if editor?.hasMarkedText() == true { return false }
        if lookoutSetup.isPresented {
            if lookoutSetup.handleKeyDown(event) { return true }
            // ⌘W still closes the Hub; anything else goes to the card's focused control.
            let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
            if modifiers == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
                close(restoreFocus: true)
                return true
            }
            return false
        }
        let fromSearchField = editor != nil && state.searchFieldFocused
        if model(for: state.tab).handleKeyDown(event, fromSearchField: fromSearchField) { return true }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let key = event.charactersIgnoringModifiers?.lowercased()
        if modifiers == .command, let key, let tab = HubTab.allCases.first(where: { String($0.shortcutDigit) == key }) {
            selectTab(tab, via: .keyboard)
            return true
        }
        if modifiers == .command, key == "f" {
            if panel?.window.isKeyWindow == false { panel?.bringToFront() }
            state.requestSearchFocus()
            return true
        }
        if modifiers == .command, key == "w" {
            close(restoreFocus: true)
            return true
        }
        guard event.keyCode == 53, modifiers.isEmpty else { return false }
        let tabModel = model(for: state.tab)
        if !tabModel.query.isEmpty {
            tabModel.query = ""
            return true
        }
        // The Hub is a window: Escape only clears the search, and never beeps.
        return true
    }

    // MARK: - Persistence

    private func savePreferences() { preferences.save(to: defaults) }

    /// Header actions for the root view.
    var headerActions: HubHeaderActions {
        HubHeaderActions(select: { [weak self] in self?.selectTab($0, via: .click) },
                         moveToDock: { [weak self] in self?.moveToDock() })
    }
}

// MARK: - HubShell

extension HubCoordinator: HubShell {
    func select(_ tab: HubTab) { selectTab(tab, via: nil) }

    func focusSearchField() {
        if panel?.window.isKeyWindow == false { panel?.bringToFront() }
        // Tabs call this when typing in their content moves into search; keep the typed text intact.
        state.requestSearchFocus(caretAtEnd: true)
    }

    func focusContent() {
        state.requestContentFocus()
        if let panel, panel.window.firstResponder is NSTextView {
            panel.window.makeFirstResponder(panel.contentResponder)
        }
    }
}

/// Binds the root view to the coordinator: the header search follows the visible tab's model.
private struct HubCoordinatorView: View {
    let hub: HubCoordinator

    var body: some View {
        let model = hub.model(for: hub.state.tab)
        HubRootView(state: hub.state,
                    query: Binding(get: { model.query }, set: { model.query = $0 }),
                    prompt: model.searchPrompt,
                    actions: hub.headerActions,
                    extras: hub.lookoutSetup.isPresented ? nil : model.searchExtras) { tab in
            HubTabView(hub: hub, tab: tab)
        } overlay: {
            if hub.lookoutSetup.isPresented {
                LookoutSetupOverlay(setup: hub.lookoutSetup, reduceMotion: hub.state.reduceMotion,
                                    reduceTransparency: hub.state.reduceTransparency)
            }
        }
    }
}

/// One tab's content view.
private struct HubTabView: View {
    let hub: HubCoordinator
    let tab: HubTab

    var body: some View {
        switch tab {
        case .apps: HubAppsView(model: hub.apps)
        case .windows: HubWindowsView(model: hub.windows)
        case .files: HubFilesView(model: hub.files)
        }
    }
}
