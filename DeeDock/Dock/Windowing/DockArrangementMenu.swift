import AppKit

/// The **Auto-Hide**, **Position**, and **Snow** group that each dock tile's context menu shows above
/// **Settings…**, or, with ``grouped`` on, inside a **Dock** submenu that ends in **Settings…**.
///
/// One instance belongs to each panel's ``DockInteraction`` and is the target of the items it
/// builds. `NSMenuItem.target` is weak, so the owner has to outlive any menu that holds these
/// items; the interaction does.
///
/// The panel controller keeps ``autoHide``, ``alignment``, ``edge``, ``grouped``, and ``winter``
/// in step with the display's effective settings. The setters write where the display's value comes
/// from, so a change here matches the same change in Settings.
@MainActor
final class DockArrangementMenu: NSObject {
    /// This display's effective auto-hide preference.
    var autoHide = DockSettings.defaults.behavior.autoHide
    /// This display's effective along-edge alignment.
    var alignment = DockSettings.defaults.alignment
    /// This display's edge. Side docks name the choices Top, Center, and Bottom.
    var edge = DockSettings.defaults.edge
    /// Whether tile menus fold this group and their **Settings…** item into one **Dock** submenu
    /// (`DockSettings.groupTileMenus`). App tiles also read it to choose their whole layout.
    var grouped = DockSettings.defaults.groupTileMenus
    /// Saves the new auto-hide preference. Called on the main queue after the menu closes.
    var setAutoHide: ((Bool) -> Void)?
    /// Saves the chosen alignment. Called on the main queue after the menu closes, and only for a new value.
    var setAlignment: ((DockSettings.Alignment) -> Void)?
    /// DOKK Winter's app-wide settings.
    var winter = DockWinterSettings()
    /// Whether this display's dock shows winter when its mode is active: the main display's always
    /// does, the others only with **On every display**. **Snow** is checked when it shows here.
    var winterHere = true
    /// Saves new DOKK Winter settings for every dock. Called on the main queue after the menu closes.
    /// Nil leaves **Snow** out of the group.
    var setWinter: ((DockWinterSettings) -> Void)?

    /// Whether the panel wired both setters. Previews leave them nil and get no group.
    private var isWired: Bool { setAutoHide != nil && setAlignment != nil }

    /// Appends a separator and the group, the classic layout's rows above **Settings…**. Adds
    /// nothing when no setter is wired, as in previews. Ignores ``grouped``.
    func addItems(to menu: NSMenu) {
        guard isWired else { return }
        menu.addItem(.separator())
        appendGroup(to: menu)
    }

    /// Ends a tile menu with the group and the tile's own **Settings…** item.
    ///
    /// Classic: a separator, the group, another separator, and `settings`. Grouped: a separator
    /// and the ``dockMenuItem(settings:)`` submenu. `settings` keeps its own target and action.
    func addItems(to menu: NSMenu, settings: NSMenuItem) {
        if grouped {
            menu.addItem(.separator())
            menu.addItem(dockMenuItem(settings: settings))
        } else {
            addItems(to: menu)
            menu.addItem(.separator())
            menu.addItem(settings)
        }
    }

    /// The **Dock** submenu: Auto-Hide, Position, a separator, and `settings`. Without wired
    /// setters it holds only `settings`, so the tile still reaches Settings.
    func dockMenuItem(settings: NSMenuItem) -> NSMenuItem {
        let parent = NSMenuItem(title: String(localized: .tileMenuDock), action: nil, keyEquivalent: "")
        parent.image = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: nil)
        let submenu = NSMenu()
        // The parent menus opt out of automatic enabling; a fresh submenu must too.
        submenu.autoenablesItems = false
        if isWired {
            appendGroup(to: submenu)
            submenu.addItem(.separator())
        }
        submenu.addItem(settings)
        parent.submenu = submenu
        return parent
    }

    /// The Auto-Hide row, the Position submenu, and the Snow row, with no separator around them.
    private func appendGroup(to menu: NSMenu) {
        let hide = NSMenuItem(title: String(localized: .dockMenuAutoHide), action: #selector(toggleAutoHide), keyEquivalent: "")
        hide.target = self
        hide.state = autoHide ? .on : .off
        hide.image = NSImage(systemSymbolName: "dock.arrow.down.rectangle", accessibilityDescription: nil)
        menu.addItem(hide)

        let position = NSMenuItem(title: String(localized: .dockMenuPosition), action: nil, keyEquivalent: "")
        position.image = NSImage(systemSymbolName: edge.isVertical ? "align.vertical.center" : "align.horizontal.center",
                                 accessibilityDescription: nil)
        let submenu = NSMenu()
        // The parent menus opt out of automatic enabling; a fresh submenu must too.
        submenu.autoenablesItems = false
        for option in DockSettings.Alignment.settingsOptions(edge: edge) {
            let entry = NSMenuItem(title: String(localized: option.title), action: #selector(chooseAlignment(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = option.value.rawValue
            entry.state = option.value == alignment ? .on : .off
            entry.image = NSImage(systemSymbolName: option.symbol, accessibilityDescription: nil)
            submenu.addItem(entry)
        }
        position.submenu = submenu
        menu.addItem(position)

        guard setWinter != nil else { return }
        let snow = NSMenuItem(title: String(localized: .dockMenuSnow), action: #selector(toggleSnow), keyEquivalent: "")
        snow.target = self
        // Checked when snow is on this dock now, so Seasonal outside winter reads as off.
        snow.state = winterHere && DockWinterSeason.isActive(winter.mode, on: .now) ? .on : .off
        snow.image = NSImage(systemSymbolName: "snowflake", accessibilityDescription: nil)
        menu.addItem(snow)
    }

    // Both writes reconfigure the panel, so they wait until the menu has finished closing,
    // like the tile menus' other actions that move or reshape the dock.
    @objc private func toggleAutoHide() {
        let enabled = !autoHide, set = setAutoHide
        DispatchQueue.main.async { Analytics.performing(.menu) { set?(enabled) } }
    }

    /// Hides the snow everywhere, or shows it on this dock. Showing picks Seasonal during winter,
    /// so the snow still leaves on its own in spring, and Always outside it, where Seasonal would
    /// show nothing. On a display other than the main one it also turns on **On every display**.
    @objc private func toggleSnow() {
        let now = Date.now
        var next = winter
        if winterHere && DockWinterSeason.isActive(winter.mode, on: now) {
            next.mode = .off
        } else {
            if !DockWinterSeason.isActive(next.mode, on: now) {
                next.mode = DockWinterSeason.isActive(.seasonal, on: now) ? .seasonal : .always
            }
            if !winterHere { next.everyDisplay = true }
        }
        let set = setWinter, previous = winter.mode
        DispatchQueue.main.async {
            Analytics.performing(.menu) { set?(next) }
            if next.mode != previous { Analytics.track(.winterModeChanged(from: previous, to: next.mode, source: .menu)) }
        }
    }

    @objc private func chooseAlignment(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let value = DockSettings.Alignment(rawValue: raw),
              value != alignment else { return }
        let set = setAlignment
        DispatchQueue.main.async { Analytics.performing(.menu) { set?(value) } }
    }
}

extension NSMenu {
    /// Ends a dock tile's context menu with the arrangement group and the tile's `settings` item,
    /// classic or grouped as `arrangement` says. Without an arrangement menu, as when a tile has
    /// lost its interaction, it adds a separator and `settings`.
    @MainActor
    func addTileMenuEnding(_ arrangement: DockArrangementMenu?, settings: NSMenuItem) {
        if let arrangement {
            arrangement.addItems(to: self, settings: settings)
        } else {
            addItem(.separator())
            addItem(settings)
        }
    }
}
