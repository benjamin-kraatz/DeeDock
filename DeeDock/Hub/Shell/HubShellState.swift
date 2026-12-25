import SwiftUI

/// The stages of the open and close transitions.
enum HubPresentationPhase: Equatable {
    /// Before the open animation: smaller, nearer the dock, and blurred.
    case entering
    /// On screen at rest.
    case shown
    /// During the close animation: slightly smaller.
    case leaving
}

/// Observable presentation state the Hub's SwiftUI views read.
///
/// The ``HubCoordinator`` and ``HubPanelController`` write it on the main actor; views only read
/// it and report focus changes back through ``searchFieldFocused``.
@MainActor @Observable
final class HubShellState {
    /// The visible tab.
    var tab: HubTab
    /// +1 when the last switch moved right in the switcher, -1 when it moved left. Content slides
    /// in from that side.
    private(set) var switchDirection: CGFloat = 1
    /// Whether the window opens where the person put it rather than at its default place above the
    /// dock. The header then offers the way back.
    var isMoved = false
    /// The point of the window nearest its DOKK tile; the open and close transitions scale about it.
    var transitionOrigin: UnitPoint = .bottom
    /// The edge of the dock the Hub opened from. The transitions travel toward it.
    var dockEdge: DockEdge = .bottom
    /// Drives the open and close transitions of the glass and its content.
    var phase: HubPresentationPhase = .entering
    /// Incremented to move keyboard focus to the search field.
    private(set) var searchFocusRequest = 0
    /// Whether the latest search-focus request should leave the caret after the text instead of
    /// selecting it all. Type-to-search sets it, so the next keystroke appends rather than replaces.
    private(set) var searchFocusPlacesCaretAtEnd = false
    /// Incremented to take keyboard focus out of the search field.
    private(set) var contentFocusRequest = 0
    /// Mirrors the search field's focus, so key routing can tell the tab where an event came from.
    var searchFieldFocused = false
    /// Reduce Motion, read from the workspace on open and on change
    /// (`HubPanelController.readAccessibilityOptions()`). The open and close transitions depend on it.
    var reduceMotion = false
    /// Reduce Transparency, read like ``reduceMotion``. The glass falls back to an opaque fill.
    var reduceTransparency = false
    /// Increase Contrast, read like ``reduceMotion``. The glass takes a stronger tint.
    var increaseContrast = false
    /// Whether the glass carries its readability tint (`DockSettings.hubGlassTint`). The dock
    /// coordinator sets it on launch and on every settings change, so an open Hub follows the switch.
    var glassTint = true

    init(tab: HubTab) {
        self.tab = tab
    }

    /// Switches tabs and records the direction for the content transition.
    func select(_ tab: HubTab) {
        guard tab != self.tab else { return }
        let order = HubTab.allCases
        let from = order.firstIndex(of: self.tab) ?? 0
        let to = order.firstIndex(of: tab) ?? 0
        switchDirection = to > from ? 1 : -1
        self.tab = tab
    }

    func requestSearchFocus(caretAtEnd: Bool = false) {
        searchFocusPlacesCaretAtEnd = caretAtEnd
        searchFocusRequest += 1
    }
    func requestContentFocus() { contentFocusRequest += 1 }
}

extension HubShellState {
    /// Deterministic state for previews: shown, with the given tab.
    static func preview(tab: HubTab, moved: Bool = false, reduceTransparency: Bool = false,
                        increaseContrast: Bool = false, glassTint: Bool = true) -> HubShellState {
        let state = HubShellState(tab: tab)
        state.isMoved = moved
        state.phase = .shown
        state.reduceTransparency = reduceTransparency
        state.increaseContrast = increaseContrast
        state.glassTint = glassTint
        return state
    }
}
