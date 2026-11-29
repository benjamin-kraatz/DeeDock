import Foundation

/// The order of an app tile's context menu, decided from plain facts so it can be tested without
/// AppKit. `DockContextMenuBridge` turns each ``Entry`` into menu items.
///
/// Two layouts exist. ``classic(_:)`` is the long list every version before DEE-167 showed, kept
/// row for row for people who turn **Group tile menu items** off. ``grouped(_:)`` keeps the
/// everyday commands at the top level and folds pin management and the less frequent tools into
/// an **Options** submenu, and the dock's own settings into a **Dock** submenu.
nonisolated struct ApplicationTileMenuPlan: Equatable, Sendable {
    /// What the plan is built from: the tile and its app at the moment the menu opens.
    struct Inputs: Sendable {
        /// `DockSettings.groupTileMenus`.
        var grouped: Bool
        /// Whether the app bundle can be found. Unavailable apps offer no Open, Finder, or Melt rows.
        var isAvailable: Bool
        var isRunning: Bool
        /// A quit app whose processes kept running. Its Stop item takes Quit's place.
        var isRunningInBackground: Bool
        var isPinned: Bool
        /// Whether this dock offers the Islands submenu at all.
        var hasIslands: Bool
        /// Whether another display can receive a copy of this pin.
        var hasPinDestinations: Bool
        /// Whether App Melt is wired, so **Fuse with Another App** can show.
        var hasMelt: Bool
        /// Whether Badge Memory is wired, so **Badge Details** can show.
        var hasBadgeMemory: Bool
        /// Whether the app put rows in its macOS Dock menu that DOKK read before opening.
        var hasDockMenuEntries: Bool
        /// From `ApplicationContextMenuProjection.applicationActions`, in its order.
        var applicationActions: [ApplicationMenuAction]
    }

    /// One row, or one run of rows, in the menu.
    indirect enum Entry: Equatable, Sendable {
        case separator
        /// Every row the app put in its macOS Dock menu, with its own separators.
        case dockMenuEntries
        /// **Fuse with Another App**, with the App Melt window chooser as its submenu.
        case melt
        case badgeMemory
        case open
        case openFiles
        case showInFinder
        /// Hide or Show, Bring All to Front, Quit, or Stop Running in Background.
        case applicationAction(ApplicationMenuAction)
        /// **Pin** or **Unpin**, by the tile's state.
        case pin
        /// Move Left, or Move Up on a side dock.
        case movePrevious
        /// Move Right, or Move Down on a side dock.
        case moveNext
        case islands
        case pinOnDisplay
        /// The classic **Auto-Hide** and **Position** rows, which bring their own leading separator.
        case arrangement
        case settings
        /// The **Options** submenu and its rows.
        case options([Entry])
        /// The **Dock** submenu: Auto-Hide, Position, and Settings.
        case dock
    }

    /// Top-level rows in menu order.
    let entries: [Entry]

    init(_ inputs: Inputs) {
        entries = inputs.grouped ? Self.grouped(inputs) : Self.classic(inputs)
    }

    /// The layout before DEE-167, unchanged, including where separators fall.
    static func classic(_ inputs: Inputs) -> [Entry] {
        var entries: [Entry] = []
        if inputs.isAvailable, inputs.hasMelt { entries += [.melt, .separator] }
        if inputs.hasBadgeMemory { entries += [.badgeMemory, .separator] }
        if inputs.hasDockMenuEntries { entries += [.dockMenuEntries, .separator] }
        if inputs.isAvailable {
            entries += [.open, .openFiles]
            if inputs.applicationActions.contains(.showInFinder) { entries.append(.showInFinder) }
        }
        // A background app's Stop item takes Quit's slot, after the same separator.
        if inputs.isRunning || inputs.isRunningInBackground {
            entries.append(.separator)
            entries += processActions(inputs)
        }
        entries += [.separator, .pin]
        if inputs.isPinned { entries += [.movePrevious, .moveNext] }
        if inputs.isPinned, inputs.hasIslands { entries.append(.islands) }
        if inputs.hasPinDestinations { entries.append(.pinOnDisplay) }
        entries += [.arrangement, .separator, .settings]
        return entries
    }

    /// The DEE-167 layout. Open is left out while the app runs: clicking the tile already does
    /// that, and the system Dock omits it too.
    static func grouped(_ inputs: Inputs) -> [Entry] {
        let running = inputs.isRunning || inputs.isRunningInBackground
        var entries: [Entry] = []
        if inputs.hasDockMenuEntries { entries += [.dockMenuEntries, .separator] }
        if inputs.isAvailable {
            if !running { entries.append(.open) }
            entries.append(.openFiles)
        }
        entries.append(.separator)

        var options: [Entry] = [.pin]
        if inputs.isPinned { options += [.movePrevious, .moveNext] }
        options.append(.separator)
        if inputs.isPinned, inputs.hasIslands { options.append(.islands) }
        if inputs.hasPinDestinations { options.append(.pinOnDisplay) }
        options.append(.separator)
        if inputs.isAvailable, inputs.applicationActions.contains(.showInFinder) { options.append(.showInFinder) }
        if inputs.isAvailable, inputs.hasMelt { options.append(.melt) }
        if inputs.hasBadgeMemory { options.append(.badgeMemory) }
        entries += [.options(tidied(options)), .dock]

        if running {
            entries.append(.separator)
            entries += processActions(inputs)
        }
        return tidied(entries)
    }

    /// The running-app commands, in the projection's order. Show in Finder lives elsewhere.
    private static func processActions(_ inputs: Inputs) -> [Entry] {
        inputs.applicationActions.compactMap { action in
            switch action {
            case .setHidden, .bringAllToFront, .quit, .stopRunningInBackground: .applicationAction(action)
            case .showInFinder, .selectWindow: nil
            }
        }
    }

    /// Drops leading, trailing, and repeated separators, which appear when a group is empty.
    private static func tidied(_ entries: [Entry]) -> [Entry] {
        var result: [Entry] = []
        for entry in entries {
            if entry == .separator, result.isEmpty || result.last == .separator { continue }
            result.append(entry)
        }
        if result.last == .separator { result.removeLast() }
        return result
    }
}
