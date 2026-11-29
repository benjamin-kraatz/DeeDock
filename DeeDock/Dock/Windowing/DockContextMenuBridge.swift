import AppKit
import SwiftUI

/// Native menu ownership gives each dock a reliable tracking hold without observing unrelated menus.
struct DockContextMenuBridge: NSViewRepresentable {
    let item: DockItem
    let open: () -> Void
    let togglePin: () -> Void
    var interaction: DockInteraction? = nil
    let openSettings: () -> Void
    let tracking: (Bool) -> Void

    func makeNSView(context: Context) -> MenuView { MenuView() }

    func updateNSView(_ view: MenuView, context: Context) {
        view.item = item
        view.open = open
        view.togglePin = togglePin
        view.interaction = interaction
        view.openSettings = openSettings
        view.tracking = tracking
    }

    static func dismantleNSView(_ view: MenuView, coordinator: ()) { view.stop() }

    /// Only context-clicks reach this overlay; ordinary left-clicks remain SwiftUI button actions.
    final class MenuView: NSView, NSMenuDelegate {
        var item: DockItem?
        weak var interaction: DockInteraction?
        var open: (() -> Void)?
        var togglePin: (() -> Void)?
        var openSettings: (() -> Void)?
        var tracking: ((Bool) -> Void)?
        private var meltChooser: AppMeltWindowPickerMenu?
        private var trackedMenu: NSMenu?
        private var snapshot: ApplicationMenuSnapshot?
        private var dockMenuRead: Task<Void, Never>?
        private var dockMenuEntries: [SystemDockMenuEntry] = []

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent,
                  event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control)) else { return nil }
            return super.hitTest(point)
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func isAccessibilityElement() -> Bool { false }
        override func rightMouseDown(with event: NSEvent) { show(event) }
        override func mouseDown(with event: NSEvent) { show(event) }

        private func show(_ event: NSEvent) {
            guard let item, dockMenuRead == nil else { return }
            guard interaction?.canReadApplicationDockMenu?(item) == true,
                  let read = interaction?.readApplicationDockMenu else {
                present(event)
                return
            }
            // The read has to finish before the menu opens, because the Dock's menu opening in
            // another process can dismiss one that is already tracking. The dock stays up meanwhile.
            tracking?(true)
            dockMenuRead = Task { [weak self] in
                let entries = await read(item)
                guard let self, !Task.isCancelled else { return }
                dockMenuRead = nil
                guard self.item?.id == item.id, window != nil else {
                    tracking?(false)
                    return
                }
                dockMenuEntries = entries
                present(event)
            }
        }

        private func present(_ event: NSEvent) {
            guard let item else { return }
            meltChooser?.cancel()
            if let controller = interaction?.appMelt {
                meltChooser = AppMeltWindowPickerMenu(controller: controller)
            } else { meltChooser = nil }
            snapshot = interaction?.applicationMenuSnapshot?(item)
                ?? ApplicationMenuSnapshot(processes: [], windowState: .hidden)

            let menu = NSMenu()
            menu.delegate = self
            menu.autoenablesItems = false
            rebuild(menu)
            trackedMenu = menu

            NSMenu.popUpContextMenu(menu, with: event, for: self)
            finishTracking()
            let chooser = meltChooser
            meltChooser = nil
            if let chooser, !chooser.cancelled, let partner = chooser.selection, let controller = interaction?.appMelt {
                let source = item.resolvedURL ?? item.reference.url
                Task {
                    await controller.showSetup(first: source, partner: partner)
                    chooser.cancel()
                }
            } else {
                if chooser?.setupRequested == true, let controller = interaction?.appMelt {
                    let source = item.resolvedURL ?? item.reference.url
                    DispatchQueue.main.async { controller.showSetup(first: source) }
                }
                chooser?.cancel()
            }
        }

        /// Fills `menu` from ``ApplicationTileMenuPlan``, classic or grouped by
        /// `DockArrangementMenu.grouped`. Called once per `present`, on the menu it creates.
        private func rebuild(_ menu: NSMenu) {
            guard let item, let snapshot else { return }
            let applicationActions = ApplicationContextMenuProjection.applicationActions(
                isAvailable: item.isAvailable,
                snapshot: snapshot
            )
            // A menu has one supermenu, so the Melt chooser must leave its old parent item first.
            // That item can sit in the Options submenu, so the search covers nested menus.
            if let chooserMenu = meltChooser?.menu { Self.detach(chooserMenu, from: menu) }
            menu.removeAllItems()
            let plan = ApplicationTileMenuPlan(.init(
                grouped: interaction?.arrangementMenu.grouped ?? false,
                isAvailable: item.isAvailable,
                isRunning: snapshot.isRunning,
                isRunningInBackground: snapshot.isRunningInBackground,
                isPinned: item.isFavorite,
                hasIslands: interaction?.islands != nil,
                hasPinDestinations: interaction?.pinDestinations.isEmpty == false,
                hasMelt: interaction?.appMelt != nil,
                hasBadgeMemory: interaction?.openBadgeMemory != nil,
                hasDockMenuEntries: !dockMenuEntries.isEmpty,
                applicationActions: applicationActions
            ))
            add(plan.entries, for: item, snapshot: snapshot, to: menu)
        }

        /// Removes `submenu` from whichever item in `menu`, or in its submenus, holds it.
        private static func detach(_ submenu: NSMenu, from menu: NSMenu) {
            for entry in menu.items {
                if entry.submenu === submenu {
                    entry.submenu = nil
                } else if let nested = entry.submenu {
                    detach(submenu, from: nested)
                }
            }
        }

        /// Turns plan entries into menu items. Every target is `self`, apart from the arrangement
        /// group, whose items target the interaction's ``DockArrangementMenu``.
        private func add(_ entries: [ApplicationTileMenuPlan.Entry], for item: DockItem,
                         snapshot: ApplicationMenuSnapshot, to menu: NSMenu) {
            for entry in entries {
                switch entry {
                case .separator:
                    menu.addItem(.separator())
                case .dockMenuEntries:
                    addDockMenuEntries(dockMenuEntries, to: menu)
                case .melt:
                    let fusionItem = addItem(.meltStartWithApp, symbol: "rectangle.split.2x1", action: #selector(startMelt), to: menu)
                    if let meltChooser { fusionItem.submenu = meltChooser.menu }
                case .badgeMemory:
                    addItem(.badgeMemoryDetails, symbol: "app.badge", action: #selector(showBadgeMemory), to: menu)
                case .open:
                    addItem(.actionOpen, symbol: "arrow.up.forward.app", action: #selector(openApplication), to: menu)
                case .openFiles:
                    let files = addItem(.actionOpenFiles, action: #selector(openFiles), to: menu)
                    files.keyEquivalent = "o"
                    files.keyEquivalentModifierMask = .command
                    files.isEnabled = interaction?.openFiles != nil
                case .showInFinder:
                    addItem(.applicationMenuShowInFinder, symbol: "finder", action: #selector(showInFinder), to: menu)
                case .applicationAction(let action):
                    addApplicationAction(action, snapshot: snapshot, to: menu)
                case .pin:
                    addItem(item.isFavorite ? .actionUnpin : .actionPin,
                            symbol: item.isFavorite ? "pin.slash" : "pin",
                            action: #selector(changePin), to: menu)
                case .movePrevious:
                    addMoveItem(vertical: .actionMoveUp, horizontal: .actionMoveLeft,
                                action: #selector(movePinLeft), distance: -1, for: item, to: menu)
                case .moveNext:
                    addMoveItem(vertical: .actionMoveDown, horizontal: .actionMoveRight,
                                action: #selector(movePinRight), distance: 1, for: item, to: menu)
                case .islands:
                    menu.addItem(islandsMenuItem(for: item))
                case .pinOnDisplay:
                    if let parent = pinOnDisplayMenuItem() { menu.addItem(parent) }
                case .arrangement:
                    interaction?.arrangementMenu.addItems(to: menu)
                case .settings:
                    menu.addItem(settingsMenuItem())
                case .options(let children):
                    let parent = NSMenuItem(title: String(localized: .tileMenuOptions), action: nil, keyEquivalent: "")
                    parent.image = NSImage(systemSymbolName: "ellipsis.circle", accessibilityDescription: nil)
                    let submenu = NSMenu()
                    // The root menu opts out of automatic enabling; a fresh submenu must too, or
                    // AppKit re-enables the disabled Move items because their selectors exist on the target.
                    submenu.autoenablesItems = false
                    add(children, for: item, snapshot: snapshot, to: submenu)
                    parent.submenu = submenu
                    menu.addItem(parent)
                case .dock:
                    if let arrangement = interaction?.arrangementMenu {
                        menu.addItem(arrangement.dockMenuItem(settings: settingsMenuItem()))
                    } else {
                        menu.addItem(settingsMenuItem())
                    }
                }
            }
        }

        private func addApplicationAction(_ action: ApplicationMenuAction, snapshot: ApplicationMenuSnapshot,
                                          to menu: NSMenu) {
            switch action {
            case .setHidden:
                addItem(snapshot.allProcessesHidden ? .applicationMenuShow : .applicationMenuHide,
                        action: #selector(changeHiddenState), to: menu)
            case .bringAllToFront:
                addItem(.applicationMenuBringAllToFront, action: #selector(bringAllToFront), to: menu)
            case .quit:
                addItem(.applicationMenuQuit, action: #selector(quitApplication), to: menu)
            case .stopRunningInBackground:
                addItem(.applicationMenuStopRunningInBackground,
                        action: #selector(stopRunningInBackground), to: menu)
            case .showInFinder, .selectWindow:
                break
            }
        }

        /// A Move row named for the dock's axis, enabled only when the pin can move that way.
        private func addMoveItem(vertical: LocalizedStringResource, horizontal: LocalizedStringResource,
                                 action: Selector, distance: Int, for item: DockItem, to menu: NSMenu) {
            let title = String(localized: interaction?.layout.edge.isVertical == true ? vertical : horizontal)
            let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
            entry.target = self
            entry.isEnabled = interaction?.canMovePin?(item.id, distance) == true
            menu.addItem(entry)
        }

        /// **Pin on Display**, listing the other displays. Nil when there are none.
        private func pinOnDisplayMenuItem() -> NSMenuItem? {
            guard let destinations = interaction?.pinDestinations, !destinations.isEmpty else { return nil }
            let parent = NSMenuItem(title: String(localized: .actionPinOnDisplay), action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            for destination in destinations {
                let entry = NSMenuItem(title: destination.name, action: #selector(copyPinToDisplay(_:)), keyEquivalent: "")
                entry.target = self
                entry.representedObject = destination.id
                submenu.addItem(entry)
            }
            parent.submenu = submenu
            return parent
        }

        private func settingsMenuItem() -> NSMenuItem {
            let entry = NSMenuItem(title: String(localized: .actionSettings), action: #selector(showSettings), keyEquivalent: "")
            entry.target = self
            entry.image = NSImage(systemSymbolName: "gear", accessibilityDescription: nil)
            return entry
        }

        /// The **Islands** submenu for a pinned app: split, merge, tint, and reset for its island.
        private func islandsMenuItem(for item: DockItem) -> NSMenuItem {
            let parent = NSMenuItem(title: String(localized: .islandsMenu), action: nil, keyEquivalent: "")
            parent.image = NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: nil)
            let submenu = NSMenu()
            // The root menu already opts out of automatic enabling; a fresh submenu must too, or
            // AppKit re-enables Split and Merge because their selectors exist on the target.
            submenu.autoenablesItems = false
            let split = addItem(.islandsSplitHere, symbol: "rectangle.lefthalf.inset.filled.arrow.left", action: #selector(splitIsland), to: submenu)
            split.isEnabled = interaction?.canSplitIsland?(item.id) == true
            let vertical = interaction?.layout.edge.isVertical == true
            let previous = addItem(vertical ? .islandsMergeAbove : .islandsMergePrevious, action: #selector(mergeIslandBefore), to: submenu)
            previous.isEnabled = interaction?.canMergeIsland?(item.id, -1) == true
            let next = addItem(vertical ? .islandsMergeBelow : .islandsMergeNext, action: #selector(mergeIslandAfter), to: submenu)
            next.isEnabled = interaction?.canMergeIsland?(item.id, 1) == true
            submenu.addItem(.separator())
            let tints = NSMenuItem(title: String(localized: .islandsTint), action: nil, keyEquivalent: "")
            let tintMenu = NSMenu()
            let current = interaction?.islandTint?(item.id)
            for tint in DockIslandTint.allCases {
                let entry = NSMenuItem(title: String(localized: tint.title), action: #selector(setIslandTint(_:)), keyEquivalent: "")
                entry.target = self
                entry.representedObject = tint.rawValue
                entry.state = tint == current ? .on : .off
                tintMenu.addItem(entry)
                if tint == .automatic { tintMenu.addItem(.separator()) }
            }
            tints.submenu = tintMenu
            submenu.addItem(tints)
            submenu.addItem(.separator())
            addItem(.islandsReset, symbol: "arrow.counterclockwise", action: #selector(resetIslands), to: submenu)
            parent.submenu = submenu
            return parent
        }

        /// Adds the rows the app put in its macOS Dock menu. Their titles come from the app.
        private func addDockMenuEntries(_ entries: [SystemDockMenuEntry], to menu: NSMenu) {
            for entry in entries {
                guard !entry.isSeparator else {
                    menu.addItem(.separator())
                    continue
                }
                let row = NSMenuItem(title: entry.title, action: nil, keyEquivalent: "")
                row.isEnabled = entry.isEnabled
                row.state = entry.isChecked ? .on : .off
                if entry.children.isEmpty {
                    row.action = #selector(pressDockMenuEntry(_:))
                    row.target = self
                    row.representedObject = entry
                } else {
                    let submenu = NSMenu()
                    submenu.autoenablesItems = false
                    addDockMenuEntries(entry.children, to: submenu)
                    row.submenu = submenu
                }
                menu.addItem(row)
            }
        }

        @discardableResult
        private func addItem(_ title: LocalizedStringResource, symbol: String? = nil,
                             action: Selector, to menu: NSMenu) -> NSMenuItem {
            let entry = NSMenuItem(title: String(localized: title), action: action, keyEquivalent: "")
            entry.target = self
            if let symbol { entry.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
            menu.addItem(entry)
            return entry
        }

        func menuWillOpen(_ menu: NSMenu) { tracking?(true) }
        func menuDidClose(_ menu: NSMenu) { finishTracking() }

        @objc private func showBadgeMemory() {
            guard let item else { return }
            let action = interaction?.openBadgeMemory
            DispatchQueue.main.async { Analytics.performing(.menu) { action?(item) } }
        }

        @objc private func startMelt() {
            guard let item, let controller = interaction?.appMelt else { return }
            let url = item.resolvedURL ?? item.reference.url
            DispatchQueue.main.async { controller.showSetup(first: url) }
        }

        @objc private func openApplication() { Analytics.performing(.menu) { open?() } }

        @objc private func openFiles() {
            guard let item, item.isAvailable else { return }
            let action = interaction?.openFiles
            DispatchQueue.main.async { Analytics.performing(.menu) { action?(item) } }
        }

        @objc private func showInFinder() { perform(.showInFinder) }
        @objc private func changeHiddenState() { perform(.setHidden(!(snapshot?.allProcessesHidden ?? false))) }
        @objc private func bringAllToFront() { perform(.bringAllToFront) }
        @objc private func quitApplication() { perform(.quit) }
        @objc private func stopRunningInBackground() { perform(.stopRunningInBackground) }

        @objc private func pressDockMenuEntry(_ sender: NSMenuItem) {
            guard let item, let entry = sender.representedObject as? SystemDockMenuEntry else { return }
            let press = interaction?.pressApplicationDockMenuEntry
            DispatchQueue.main.async { Analytics.performing(.menu) { press?(entry, item) } }
        }

        private func perform(_ action: ApplicationMenuAction) {
            guard let item else { return }
            let handler = interaction?.performApplicationMenuAction
            DispatchQueue.main.async { Analytics.performing(.menu) { handler?(action, item) } }
        }

        @objc private func changePin() { Analytics.performing(.menu) { togglePin?() } }
        @objc private func movePinLeft() { if let item { Analytics.performing(.menu) { interaction?.movePin?(item.id, -1) } } }
        @objc private func movePinRight() { if let item { Analytics.performing(.menu) { interaction?.movePin?(item.id, 1) } } }
        @objc private func copyPinToDisplay(_ sender: NSMenuItem) {
            if let item, let id = sender.representedObject as? String { interaction?.copyPin?(.application(item.reference), id) }
        }
        @objc private func showSettings() { Analytics.performing(.menu) { openSettings?() } }

        @objc private func splitIsland() { if let item { Analytics.performing(.menu) { interaction?.splitIsland?(item.id) } } }
        @objc private func mergeIslandBefore() { if let item { Analytics.performing(.menu) { interaction?.mergeIsland?(item.id, -1) } } }
        @objc private func mergeIslandAfter() { if let item { Analytics.performing(.menu) { interaction?.mergeIsland?(item.id, 1) } } }
        @objc private func setIslandTint(_ sender: NSMenuItem) {
            guard let item, let raw = sender.representedObject as? String, let tint = DockIslandTint(rawValue: raw) else { return }
            Analytics.performing(.menu) { interaction?.setIslandTint?(item.id, tint) }
        }
        @objc private func resetIslands() { Analytics.performing(.menu) { interaction?.resetIslands?() } }

        private func finishTracking() {
            tracking?(false)
            trackedMenu = nil
            snapshot = nil
            dockMenuEntries = []
        }

        func stop() {
            dockMenuRead?.cancel()
            dockMenuRead = nil
            meltChooser?.cancel()
            meltChooser = nil
            trackedMenu?.cancelTracking()
            trackedMenu?.delegate = nil
            finishTracking()
            tracking = nil
            interaction = nil
            open = nil
            togglePin = nil
            openSettings = nil
        }
    }
}
