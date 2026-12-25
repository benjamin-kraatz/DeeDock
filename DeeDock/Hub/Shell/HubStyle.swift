import SwiftUI

/// Visual constants shared by the Hub shell and its tabs, taken from the approved mockup
/// (`docs/mockups/dokk-hub.html`).
enum HubStyle {
    /// Size of the window until the person resizes it, before it is fitted to the display.
    static let defaultSize = CGSize(width: 1180, height: 640)
    /// Smallest size the window can be resized to.
    static let minimumSize = CGSize(width: 900, height: 500)
    /// Gap between the dock's glass and the window at its default place.
    static let dockGap: CGFloat = 12
    /// Distance kept between the window at its default place and the visible frame's edges.
    static let screenMargin: CGFloat = 16

    /// Opacity of the tint between the glass and the content: the window background color, white in
    /// light mode and near black in dark mode.
    ///
    /// Without it the glass lets a bright, dark, or busy backdrop through strongly enough that text
    /// loses its contrast. Dark mode takes more, because light text washes out over a bright window
    /// sooner than dark text sinks into a dark wallpaper. Increase Contrast takes about the approved
    /// mockup's panel opacity (`--panel`, 0.66 dark and 0.70 light). `HubGlassMaterial` applies it,
    /// unless `DockSettings.hubGlassTint` is off.
    static func glassTintOpacity(dark: Bool, increaseContrast: Bool) -> Double {
        if increaseContrast { return 0.7 }
        return dark ? 0.45 : 0.4
    }

    static let cornerRadius: CGFloat = 16
    static let headerHeight: CGFloat = 58
    static let tabSwitcherItemWidth: CGFloat = 118
    static let searchFieldWidth: CGFloat = 300

    /// Corner radius for rows, tiles, and sidebar items.
    static let rowRadius: CGFloat = 9
    /// Corner radius for cards (suggestions, window groups, preview well).
    static let cardRadius: CGFloat = 16

    /// Open, tab pill, and reflow spring.
    static let springResponse: Double = 0.37
    static let springDamping: Double = 0.89
    static var motion: Animation { .spring(response: springResponse, dampingFraction: springDamping) }
    /// Hover lift on tiles and cards.
    static var hover: Animation { .spring(response: 0.28, dampingFraction: 0.78) }
    /// Content cross-fade when switching tabs; content slides 18 pt in the switch direction.
    static var tabContent: Animation { .spring(response: 0.3, dampingFraction: 0.9) }
    static let tabContentOffset: CGFloat = 18
    /// The window's fade as it opens; the spring carries on a little longer.
    static let openFadeDuration: TimeInterval = 0.16
    /// Going back above the dock.
    static let moveDuration: TimeInterval = 0.32
    /// Close: quick ease-in, 0.17 s, scaling to 0.94 toward the tile.
    static let closeDuration: TimeInterval = 0.17
    /// Open: starts at this scale, 14 pt toward the dock, blurred 6 pt, and springs to identity.
    static let openStartScale: CGFloat = 0.9
}
