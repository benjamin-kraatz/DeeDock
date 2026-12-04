import Foundation

/// Requested preferences; fitting a dock to a display never mutates these values.
struct DockSettings: Codable, Equatable {
    /// Physical along-edge anchor, independent of interface reading direction.
    enum Alignment: String, Codable, CaseIterable { case start = "left", center, end = "right" }
    /// Screen geometry used to measure placement; usableDesktop respects reserved system UI.
    enum PositionReference: String, Codable, CaseIterable {
        case usableDesktop, screenEdge

        /// Top placement uses reserved desktop bounds without overwriting the saved request.
        func resolved(for edge: DockEdge) -> Self { edge == .top ? .usableDesktop : self }
    }

    /// Marker for running applications, independent of keyboard selection and foreground activity.
    enum RunningIndicatorStyle: String, Codable, CaseIterable {
        case dot, bar, square, targetLock, orbit, stardust, powerBadge, hidden

        /// Withdrawn styles, mapped to Dot so a saved preference naming one still loads.
        /// Rejecting it would fail the whole settings document, not just this field.
        /// Genuinely unknown values still throw.
        private static let retired: [String: Self] = [
            "neon": .dot, "aura": .dot,
            "glitch": .dot, "plasma": .dot, "hologram": .dot, "solarFlare": .dot,
            "prism": .dot, "lavaChrome": .dot, "singularity": .dot,
        ]

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            guard let value = Self(rawValue: raw) ?? Self.retired[raw] else {
                throw DecodingError.dataCorruptedError(in: container,
                    debugDescription: "Unknown running indicator style \(raw)")
            }
            self = value
        }

        /// Whether this style has motion that **Animate indicators** can switch off.
        /// Only Stardust animates; Reduce Motion overrides the preference without rewriting it.
        var animates: Bool { self == .stardust }
    }

    /// Layers affected by idle dimming. Labels and interaction feedback remain fully readable.
    enum FadeTarget: String, Codable, CaseIterable {
        case entireDock, backgroundOnly, iconsOnly
    }

    /// Requested resting size in points; the display may require a smaller effective size.
    var iconSize: Double = 48
    /// Maximum hover scale; 1 disables magnification.
    var magnification: Double = 1.4
    /// Gap between adjacent Dock items in logical points.
    var itemSpacing: Double = 4
    /// Requested background corner radius in points; rendering caps it to half the shortest side.
    var cornerRadius: Double = 22
    var appVisibility: DockAppVisibility = .showAll
    /// Filters secondary docks' running-only apps by visible windows; preserves section settings.
    var secondaryDisplayAppsOnly = false
    /// Mirror system Dock badge text after Accessibility access is granted.
    var showAppBadges: Bool = false
    /// Draws the notification count on app badges. Off shows a smaller red dot.
    /// Shared across displays. Documents saved before this key decode as off.
    var showAppBadgeCounts: Bool = false
    /// Whether each display dock includes the trailing Shelf tile.
    var showShelf: Bool = true
    /// Whether DOKK collects notification banners and shows the notification feed tile.
    /// Off by default; reading banners needs Accessibility access. Shared across displays.
    var showNotificationFeed: Bool = false
    /// Whether closing the notification feed removes the entries that were shown while it was open.
    /// Entries that arrive while it is closed stay. Off by default; shared across displays.
    var notificationFeedClearsOnClose: Bool = false
    /// Whether each dock shows the Harbor tile. On for new installs. Installs from before that
    /// keep it off: without an explicit value, the default is the install's recorded decision
    /// (`DockSettingsRepository.harborTileDefault()`). Shared across displays.
    var showHarborTile: Bool = true
    /// Whether Harbor's global shortcuts, Option-Shift-Command-Space and Shift-Command-Space, open
    /// it from any app. One switch for both. Shared across displays.
    var harborShortcutEnabled: Bool = true
    /// Whether Harbor's running-apps strip shows each app's name under its icon. Off by default;
    /// the strip is then shallower. Shared across displays.
    var harborShowsAppNames: Bool = false
    /// Whether the DOKK Hub lays a tint over its glass so its content stays readable over bright or
    /// busy backgrounds. Off leaves the glass clear. Documents saved before this key decode as on,
    /// so existing users get the tint too. Reduce Transparency's opaque background ignores it.
    /// Shared across displays.
    var hubGlassTint: Bool = true
    /// Whether dock tile context menus fold pin management and tools into an **Options** submenu
    /// and Auto-Hide, Position, and Settings into a **Dock** submenu (DEE-167). Off keeps the
    /// earlier flat list. Documents saved before this key decode as on, so updating users get the
    /// grouped menus too. Shared across displays.
    var groupTileMenus: Bool = true
    /// Where the App Launcher tile sits. Documents saved before this key keep their
    /// `launcherAtStart` choice as `start` or `end`.
    var launcherPosition: LauncherDockPosition = .start
    /// Whether each display dock includes the shared Session Capsules tile.
    var showSessionCapsules: Bool = true
    /// Whether each display dock includes the trailing system Trash tile.
    var showTrash: Bool = true
    /// Whether Empty Trash requires DeeDock's destructive confirmation alert.
    var confirmBeforeEmptyingTrash: Bool = true
    /// Whether docks show tiles for mounted USB sticks, SD cards, and external disks.
    var showVolumes: Bool = true
    /// Whether mounted disk images get tiles too. Needs `showVolumes`.
    var showDiskImages: Bool = true
    /// Whether mounted network shares get tiles too. Needs `showVolumes`.
    var showNetworkVolumes: Bool = false
    /// Whether Time Machine backup disks get tiles too. Needs `showVolumes`. Off by default,
    /// because macOS refuses to list a backup disk until DOKK has Full Disk Access.
    var showTimeMachineVolumes: Bool = false
    /// Whether ejecting a fixed external disk asks first. Removable media ejects at once.
    var confirmBeforeEjectingDisks: Bool = true
    /// Whether hovering a running app can present its windows.
    var windowPeekEnabled: Bool = true
    /// Shows two captured windows from the same app together. Shared across displays and opt-in.
    var windowPeekSplitEnabled: Bool = false
    /// Stages an enlarged, captured image of a card the pointer dwells on. Shared across displays and opt-in.
    var windowPeekEnlargeEnabled: Bool = false
    /// Shows the hovered app's current CPU, memory, and network in Window Peek. Shared across displays and opt-in.
    /// Nothing is stored. Network is read from a private interface only while a Peek is open.
    var windowPeekResourcesEnabled: Bool = false
    var windowPeekSize: WindowPeekSize = .medium
    var windowPeekLayout: WindowPeekLayout = .grid
    var windowPeekStyle: WindowPeekStyle = .glass
    var windowPeekIncludeMinimized: Bool = true
    var windowPeekIncludeUntitled: Bool = true
    /// Seconds a pointer must remain over an app before Peek opens.
    var windowPeekHoverDelay: Double = 0.4
    /// File format for saved Window Peek markups. Copy always uses PNG.
    var windowMarkupFormat: WindowMarkupFormat = .png
    /// Where **Search Web** in a markup sends recognised text.
    var windowMarkupSearchEngine: WindowMarkupSearchEngine = .google
    /// Folder for Send to Shelf and the save panel's starting place; `nil` is `~/Pictures/DOKK Markups`.
    var windowMarkupFolder: String? = nil
    var tooltipPreset: DockTooltipPreset = .classic
    var runningIndicatorStyle: RunningIndicatorStyle = .dot
    /// Native app artwork or white line glyphs. Documents saved before this key decode as native.
    var iconStyle: DockIconStyle = .native
    /// Whether the DOKK Hub's Apps tab also draws line glyphs when opened from this dock. On by
    /// default, but it applies only while `iconStyle` is `.line`, so turning Line off restores native
    /// artwork without rewriting this preference. (Documents may still hold a retired
    /// `launcherStyle` key from the Compact and Full Launcher styles; decoding ignores it.)
    var launcherLineIcons: Bool = true
    /// When line glyphs play their motion. Documents saved before this key decode as `.hover`. It
    /// applies only while `iconStyle` is `.line`.
    var lineIconMotion: LineIconMotionPlayback = .hover
    /// Whether Stardust twinkles. Drawn styles are always still, and Reduce Motion
    /// overrides this without rewriting the saved preference.
    var animateIndicators: Bool = true
    /// Artwork motion for cold app launches; Reduce Motion uses progress feedback instead.
    var launchAnimation: DockLaunchAnimation = .bounce
    /// Optional soap-bubble bursts on pin click and drop. Off by default, and Reduce Motion
    /// suppresses playback without rewriting this preference.
    var soapBubbleEffects: Bool = false
    var edge: DockEdge = .bottom
    var alignment: Alignment = .center
    /// Signed displacement from the alignment anchor, in points; positive moves right on horizontal docks and down on side docks.
    var alongEdgeOffset: Double = 0
    /// Distance in points from the chosen reference edge to the glass outer edge.
    var edgeDistance: Double = 8
    var positionReference: PositionReference = .usableDesktop

    /// Hiding the material retains its opacity preference and the dock geometry.
    var showBackground: Bool = true
    /// Legacy preference retained for round trips; native glass ignores steady-state opacity.
    var backgroundOpacity: Double = 100
    var fadeWhenIdle: Bool = false
    var fadeTarget: DockSettings.FadeTarget = .entireDock
    /// Percentage of normal artwork opacity retained after the idle delay.
    var idleOpacity: Double = 40
    /// Seconds without dock interaction, snapped to one-second steps.
    var idleDelay: Double = 3
    var fadeOutDuration: Double = 0.3
    var restoreDuration: Double = 0.1

    var behavior = DockBehaviorSettings()
    /// Island glass: whether the dock splits into tinted islands and how they are drawn. App-wide;
    /// which pins form which island is per display (`DockIslandPlan`).
    var islands = DockIslandSettings()
    /// DOKK Winter: snow cap, frost, and snowfall on the glass. App-wide, off by default.
    var winter = DockWinterSettings()

    static let defaults = DockSettings()

    /// Decoder `userInfo` entry holding the install's Harbor tile default as a `Bool`. A document
    /// without `showHarborTile` decodes to that value; without the entry it decodes as off,
    /// because such a document predates the tile defaulting on.
    static let harborTileDefaultKey = CodingUserInfoKey(rawValue: "dock.harborTileDefault")!

    /// Rejects malformed persisted or transient input before it can enter geometry calculations.
    var isValid: Bool {
        (0...100).contains(backgroundOpacity) && (0...100).contains(idleOpacity)
            && (0...30).contains(idleDelay) && (0...2).contains(fadeOutDuration)
            && (0...0.5).contains(restoreDuration)
            && [backgroundOpacity, idleOpacity, idleDelay, fadeOutDuration, restoreDuration].allSatisfy(\.isFinite)
            && behavior.isValid && islands.isValid && (32...96).contains(iconSize) && (1...2).contains(magnification)
            && (0...24).contains(itemSpacing) && (0...100).contains(cornerRadius)
            && (0.2...1).contains(windowPeekHoverDelay)
            && (-1000...1000).contains(alongEdgeOffset) && (0...300).contains(edgeDistance)
            && [iconSize, magnification, itemSpacing, cornerRadius, windowPeekHoverDelay, alongEdgeOffset, edgeDistance].allSatisfy(\.isFinite)
    }

    /// Snaps valid values to the controls' precision. Invalid values have no normalized result.
    var normalized: DockSettings? {
        guard isValid else { return nil }
        var result = self
        result.backgroundOpacity = (backgroundOpacity / 10).rounded() * 10
        result.idleOpacity = (idleOpacity / 5).rounded() * 5
        result.idleDelay = idleDelay.rounded()
        result.fadeOutDuration = (fadeOutDuration * 20).rounded() / 20
        result.restoreDuration = (restoreDuration * 20).rounded() / 20
        result.behavior = behavior.normalized!
        result.islands = islands.normalized!
        result.iconSize = iconSize.rounded()
        result.magnification = (magnification * 20).rounded() / 20
        result.itemSpacing = itemSpacing.rounded()
        result.cornerRadius = cornerRadius.rounded()
        result.windowPeekHoverDelay = (windowPeekHoverDelay * 10).rounded() / 10
        result.alongEdgeOffset = alongEdgeOffset.rounded()
        result.edgeDistance = edgeDistance.rounded()
        return result
    }
}


extension DockSettings {
    private enum CodingKeys: String, CodingKey {
        case showBackground, backgroundOpacity, fadeWhenIdle, fadeTarget, idleOpacity, idleDelay, fadeOutDuration, restoreDuration
        case showAppBadges, showAppBadgeCounts
        case launcherPosition, appVisibility, secondaryDisplayAppsOnly, showShelf, showNotificationFeed, notificationFeedClearsOnClose, showHarborTile, harborShortcutEnabled, harborShowsAppNames, showSessionCapsules, showTrash, confirmBeforeEmptyingTrash, tooltipPreset
        case hubGlassTint, groupTileMenus
        case showVolumes, showDiskImages, showNetworkVolumes, showTimeMachineVolumes, confirmBeforeEjectingDisks
        case windowPeekEnabled, windowPeekSplitEnabled, windowPeekEnlargeEnabled, windowPeekResourcesEnabled
        case windowPeekSize, windowPeekLayout, windowPeekStyle
        case windowPeekIncludeMinimized, windowPeekIncludeUntitled, windowPeekHoverDelay
        case windowMarkupFormat, windowMarkupSearchEngine, windowMarkupFolder
        case iconSize, magnification, itemSpacing, cornerRadius, runningIndicatorStyle, iconStyle, launcherLineIcons, lineIconMotion, animateIndicators, launchAnimation, soapBubbleEffects, edge, alignment, positionReference, behavior
        case alongEdgeOffset = "horizontalOffset"
        case edgeDistance = "bottomDistance"
        case islands, winter
    }

    /// Keys read once to migrate older documents, never written.
    private enum LegacyCodingKeys: String, CodingKey { case launcherAtStart }

    /// Only an absent new key receives defaults. Existing required keys and malformed values still throw.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        showBackground = values.contains(.showBackground) ? try values.decode(Bool.self, forKey: .showBackground) : true
        backgroundOpacity = values.contains(.backgroundOpacity) ? try values.decode(Double.self, forKey: .backgroundOpacity) : 100
        fadeWhenIdle = values.contains(.fadeWhenIdle) ? try values.decode(Bool.self, forKey: .fadeWhenIdle) : false
        fadeTarget = values.contains(.fadeTarget) ? try values.decode(DockSettings.FadeTarget.self, forKey: .fadeTarget) : .entireDock
        idleOpacity = values.contains(.idleOpacity) ? try values.decode(Double.self, forKey: .idleOpacity) : 40
        idleDelay = values.contains(.idleDelay) ? try values.decode(Double.self, forKey: .idleDelay) : 3
        fadeOutDuration = values.contains(.fadeOutDuration) ? try values.decode(Double.self, forKey: .fadeOutDuration) : 0.3
        restoreDuration = values.contains(.restoreDuration) ? try values.decode(Double.self, forKey: .restoreDuration) : 0.1
        appVisibility = values.contains(.appVisibility) ? try values.decode(DockAppVisibility.self, forKey: .appVisibility) : .showAll
        secondaryDisplayAppsOnly = values.contains(.secondaryDisplayAppsOnly)
            ? try values.decode(Bool.self, forKey: .secondaryDisplayAppsOnly) : false
        showAppBadges = try values.decodeIfPresent(Bool.self, forKey: .showAppBadges) ?? false
        showAppBadgeCounts = try values.decodeIfPresent(Bool.self, forKey: .showAppBadgeCounts) ?? false
        showShelf = try values.decodeIfPresent(Bool.self, forKey: .showShelf) ?? true
        showNotificationFeed = try values.decodeIfPresent(Bool.self, forKey: .showNotificationFeed) ?? false
        notificationFeedClearsOnClose = try values.decodeIfPresent(Bool.self, forKey: .notificationFeedClearsOnClose) ?? false
        // An untouched tile follows the install's recorded decision, which is off for documents
        // saved before the tile defaulted on.
        showHarborTile = try values.decodeIfPresent(Bool.self, forKey: .showHarborTile)
            ?? (decoder.userInfo[Self.harborTileDefaultKey] as? Bool ?? false)
        harborShortcutEnabled = try values.decodeIfPresent(Bool.self, forKey: .harborShortcutEnabled) ?? true
        harborShowsAppNames = try values.decodeIfPresent(Bool.self, forKey: .harborShowsAppNames) ?? false
        hubGlassTint = try values.decodeIfPresent(Bool.self, forKey: .hubGlassTint) ?? true
        groupTileMenus = try values.decodeIfPresent(Bool.self, forKey: .groupTileMenus) ?? true
        let legacy = try decoder.container(keyedBy: LegacyCodingKeys.self)
        launcherPosition = try values.decodeIfPresent(LauncherDockPosition.self, forKey: .launcherPosition)
            ?? LauncherDockPosition(legacyAtStart: legacy.decodeIfPresent(Bool.self, forKey: .launcherAtStart) ?? true)
        showSessionCapsules = try values.decodeIfPresent(Bool.self, forKey: .showSessionCapsules) ?? true
        showTrash = values.contains(.showTrash) ? try values.decode(Bool.self, forKey: .showTrash) : true
        confirmBeforeEmptyingTrash = values.contains(.confirmBeforeEmptyingTrash)
            ? try values.decode(Bool.self, forKey: .confirmBeforeEmptyingTrash) : true
        showVolumes = try values.decodeIfPresent(Bool.self, forKey: .showVolumes) ?? true
        showDiskImages = try values.decodeIfPresent(Bool.self, forKey: .showDiskImages) ?? true
        showNetworkVolumes = try values.decodeIfPresent(Bool.self, forKey: .showNetworkVolumes) ?? false
        showTimeMachineVolumes = try values.decodeIfPresent(Bool.self, forKey: .showTimeMachineVolumes) ?? false
        confirmBeforeEjectingDisks = try values.decodeIfPresent(Bool.self, forKey: .confirmBeforeEjectingDisks) ?? true
        windowPeekEnabled = try values.decodeIfPresent(Bool.self, forKey: .windowPeekEnabled) ?? true
        windowPeekSplitEnabled = try values.decodeIfPresent(Bool.self, forKey: .windowPeekSplitEnabled) ?? false
        windowPeekEnlargeEnabled = try values.decodeIfPresent(Bool.self, forKey: .windowPeekEnlargeEnabled) ?? false
        windowPeekResourcesEnabled = try values.decodeIfPresent(Bool.self, forKey: .windowPeekResourcesEnabled) ?? false
        windowPeekSize = try values.decodeIfPresent(WindowPeekSize.self, forKey: .windowPeekSize) ?? .medium
        windowPeekLayout = try values.decodeIfPresent(WindowPeekLayout.self, forKey: .windowPeekLayout) ?? .grid
        windowPeekStyle = try values.decodeIfPresent(WindowPeekStyle.self, forKey: .windowPeekStyle) ?? .glass
        windowPeekIncludeMinimized = try values.decodeIfPresent(Bool.self, forKey: .windowPeekIncludeMinimized) ?? true
        windowPeekIncludeUntitled = try values.decodeIfPresent(Bool.self, forKey: .windowPeekIncludeUntitled) ?? true
        windowPeekHoverDelay = try values.decodeIfPresent(Double.self, forKey: .windowPeekHoverDelay) ?? 0.4
        windowMarkupFormat = try values.decodeIfPresent(WindowMarkupFormat.self, forKey: .windowMarkupFormat) ?? .png
        windowMarkupSearchEngine = try values.decodeIfPresent(WindowMarkupSearchEngine.self,
                                                              forKey: .windowMarkupSearchEngine) ?? .google
        windowMarkupFolder = try values.decodeIfPresent(String.self, forKey: .windowMarkupFolder)
        tooltipPreset = values.contains(.tooltipPreset) ? try values.decode(DockTooltipPreset.self, forKey: .tooltipPreset) : .classic
        iconSize = try values.decode(Double.self, forKey: .iconSize)
        magnification = try values.decode(Double.self, forKey: .magnification)
        itemSpacing = try values.decodeIfPresent(Double.self, forKey: .itemSpacing) ?? 4
        cornerRadius = values.contains(.cornerRadius) ? try values.decode(Double.self, forKey: .cornerRadius) : 22
        runningIndicatorStyle = values.contains(.runningIndicatorStyle)
            ? try values.decode(RunningIndicatorStyle.self, forKey: .runningIndicatorStyle) : .dot
        iconStyle = try values.decodeIfPresent(DockIconStyle.self, forKey: .iconStyle) ?? .native
        launcherLineIcons = try values.decodeIfPresent(Bool.self, forKey: .launcherLineIcons) ?? true
        lineIconMotion = try values.decodeIfPresent(LineIconMotionPlayback.self, forKey: .lineIconMotion) ?? .hover
        animateIndicators = values.contains(.animateIndicators)
            ? try values.decode(Bool.self, forKey: .animateIndicators) : true
        launchAnimation = values.contains(.launchAnimation)
            ? try values.decode(DockLaunchAnimation.self, forKey: .launchAnimation) : Self.defaults.launchAnimation
        soapBubbleEffects = try values.decodeIfPresent(Bool.self, forKey: .soapBubbleEffects) ?? false
        edge = values.contains(.edge) ? try values.decode(DockEdge.self, forKey: .edge) : .bottom
        alignment = try values.decode(Alignment.self, forKey: .alignment)
        alongEdgeOffset = try values.decode(Double.self, forKey: .alongEdgeOffset)
        edgeDistance = try values.decode(Double.self, forKey: .edgeDistance)
        positionReference = try values.decode(PositionReference.self, forKey: .positionReference)
        behavior = values.contains(.behavior) ? try values.decode(DockBehaviorSettings.self, forKey: .behavior) : DockBehaviorSettings()
        islands = try values.decodeIfPresent(DockIslandSettings.self, forKey: .islands) ?? DockIslandSettings()
        winter = try values.decodeIfPresent(DockWinterSettings.self, forKey: .winter) ?? DockWinterSettings()
    }
}
