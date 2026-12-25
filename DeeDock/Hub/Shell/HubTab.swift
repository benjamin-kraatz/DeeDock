import AppKit

/// The Hub's top-level tabs, in switcher order (⌘1, ⌘2, ⌘3).
enum HubTab: String, CaseIterable, Codable, Sendable, Identifiable {
    case apps
    case windows
    case files

    var id: Self { self }
}

/// Why a tab stopped being visible, passed to ``HubTabModel/hubTabDidDisappear(_:)``.
enum HubTabExit: Sendable {
    /// Another tab was selected in the open Hub.
    case switchedTab
    /// The Hub closed, including a close-and-reopen that moves it to another display.
    case closed
}

/// Services the Hub shell offers to its tabs.
///
/// One shell exists per app; it owns the window and the header (tab switcher and search field). All members are main-actor isolated.
@MainActor
protocol HubShell: AnyObject {
    /// Closes the Hub. Nothing a tab does closes it otherwise: it stays open after launching an app
    /// or opening a file, like a Finder window.
    func close()

    /// Switches the visible tab with the same transition as the switcher.
    func select(_ tab: HubTab)

    /// Moves keyboard focus to the header search field.
    func focusSearchField()

    /// Gives keyboard focus back to the tab's content (after the search field ends editing).
    func focusContent()
}

/// A tab's model as seen by the shell.
///
/// The shell binds its header search field to `query` while the tab is visible, forwards key
/// events, and reports visibility so tabs can start and stop discovery and file-system monitors.
@MainActor
protocol HubTabModel: AnyObject {
    /// Text in the header search field for this tab. Each tab keeps its own query.
    var query: String { get set }

    /// Placeholder for the header search field while this tab is visible.
    var searchPrompt: LocalizedStringResource { get }

    /// The tab became visible in an open Hub. Start discovery or monitors here; `shell` stays valid
    /// until the matching `hubTabDidDisappear(_:)`.
    func hubTabDidAppear(shell: HubShell)

    /// The tab was hidden or the Hub closed. Cancel discovery and stop monitors here.
    /// - Parameter exit: Whether another tab took its place or the Hub closed.
    func hubTabDidDisappear(_ exit: HubTabExit)

    /// A key-down event while the Hub is key and this tab is visible.
    ///
    /// The shell offers every event to the tab first, including those typed into the header search
    /// field (arrows, Return, Tab). It handles ⌘1–⌘3, ⌘F, and Escape itself only when this returns
    /// `false`. Escape falls back to clearing `query`.
    /// - Returns: `true` when the tab consumed the event.
    func handleKeyDown(_ event: NSEvent, fromSearchField: Bool) -> Bool

    /// What the tab adds to the header search field: a token and a drop well (Files' search with a picture). Nil
    /// for a plain text field.
    var searchExtras: (any HubSearchExtras)? { get }
}

extension HubTabModel {
    var searchExtras: (any HubSearchExtras)? { nil }
}
