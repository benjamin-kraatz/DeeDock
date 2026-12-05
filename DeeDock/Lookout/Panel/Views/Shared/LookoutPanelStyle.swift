import SwiftUI

/// The Lookout panel's measures and colors from the approved mockup (`docs/mockups/lookout-clipboard-panel.html`):
/// `--clip`, `--clipSoft`, `--accentSel`, `--accentLine`, `--chip`, `--chipHi`, `--line`, `--card2`, `--side`,
/// `--toast`, for light and dark. Lookout's own accent, mark and card colors come from `LookoutTheme`.
struct LookoutPanelStyle {
    static let cornerRadius: CGFloat = 22
    static let queryRowHeight: CGFloat = 60
    static let scopeBarHeight: CGFloat = 36
    static let hintsBarHeight: CGFloat = 34
    static let previewWidth: CGFloat = 330
    static let rowCornerRadius: CGFloat = 10
    /// The preview pane's padding at its sides and top.
    static let previewPadding: CGFloat = 18

    /// The size of a picture `aspectRatio` wide-to-tall in the preview pane: as wide as the pane's content, at most
    /// `maxHeight` tall. Explicit, because the pane's content scrolls and a scroll view proposes no height to fit in.
    static func previewPictureSize(aspectRatio: CGFloat, maxHeight: CGFloat) -> CGSize {
        let width = previewWidth - 2 * previewPadding
        guard aspectRatio > 0, aspectRatio.isFinite else { return CGSize(width: width, height: maxHeight) }
        let height = min(maxHeight, width / aspectRatio)
        return CGSize(width: min(width, height * aspectRatio), height: height)
    }

    let scheme: ColorScheme

    init(_ scheme: ColorScheme) { self.scheme = scheme }

    private var isDark: Bool { scheme == .dark }

    /// Clipboard's accent: the section title, clip icons, the Pinned tag.
    var clip: Color {
        isDark ? Color(red: 191 / 255, green: 156 / 255, blue: 1) : Color(red: 122 / 255, green: 79 / 255, blue: 214 / 255)
    }
    var clipSoft: Color {
        isDark ? Color(red: 191 / 255, green: 156 / 255, blue: 1).opacity(0.15)
            : Color(red: 122 / 255, green: 79 / 255, blue: 214 / 255).opacity(0.11)
    }
    /// The selected row's fill and hairline.
    var selection: Color {
        isDark ? Color(red: 10 / 255, green: 132 / 255, blue: 1).opacity(0.30)
            : Color(red: 0, green: 122 / 255, blue: 1).opacity(0.17)
    }
    var selectionLine: Color {
        isDark ? Color(red: 64 / 255, green: 156 / 255, blue: 1).opacity(0.55)
            : Color(red: 0, green: 122 / 255, blue: 1).opacity(0.42)
    }
    /// Quiet fills: tags, pills, icons' wells.
    var chip: Color { isDark ? .white.opacity(0.07) : .black.opacity(0.05) }
    /// The on pill, a hovered button.
    var chipHigh: Color { isDark ? .white.opacity(0.12) : .black.opacity(0.09) }
    /// A hovered control that already rests on `chipHigh` (the answer card's Copy).
    var chipHover: Color { isDark ? .white.opacity(0.19) : .black.opacity(0.14) }
    var line: Color { isDark ? .white.opacity(0.08) : .black.opacity(0.075) }
    var strongLine: Color { isDark ? .white.opacity(0.15) : .black.opacity(0.12) }
    /// A hovered row; the preview's text well.
    var card: Color { isDark ? .white.opacity(0.045) : .white.opacity(0.55) }
    /// The preview column's tint.
    var side: Color { isDark ? .black.opacity(0.12) : .white.opacity(0.3) }
    /// The toast's dark pill, in both appearances.
    var toast: Color { isDark ? Color(red: 50 / 255, green: 51 / 255, blue: 60 / 255).opacity(0.95)
        : Color(red: 40 / 255, green: 40 / 255, blue: 46 / 255).opacity(0.92) }
    /// Delete's red.
    static let danger = Color(red: 1, green: 105 / 255, blue: 97 / 255)
    /// The toast's Undo link.
    static let toastLink = Color(red: 100 / 255, green: 210 / 255, blue: 1)

    /// The panel's far shadow (`0 30px 90px var(--shadow)`): black on dark, a blue-grey on light so it reads as depth
    /// rather than dirt on a bright wallpaper.
    var shadow: Color {
        isDark ? .black.opacity(0.5) : Color(red: 30 / 255, green: 30 / 255, blue: 60 / 255).opacity(0.24)
    }
    /// The hairline just outside the glass (`0 0 0 .5px rgba(0,0,0,.35)`), which keeps its edge on a bright backdrop.
    var outerLine: Color { .black.opacity(isDark ? 0.35 : 0.14) }
}

/// The panel's motion from the mockup: a spring open (`cubic-bezier(.2,.9,.25,1.12)` over 0.34 s, from 96.5 % and
/// 6 pt up), a quicker ease away, and plain fades under Reduce Motion.
enum LookoutPanelMotion {
    static func present(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.34, dampingFraction: 0.78)
    }

    static func dismiss(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.15) : .easeIn(duration: 0.16)
    }

    /// The selection highlight moving between rows, and the "on" pill moving between scopes and choices.
    static func selection(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.86)
    }

    /// A chip, a toast or the sheet popping in (`@keyframes pop`).
    static func pop(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.28, dampingFraction: 0.68)
    }

    /// A new clip sliding into "Recent clips" (`@keyframes slide`, 0.45 s), and a deleted one leaving. A spring with
    /// the curve's slight overshoot, so the rows it pushes settle rather than stop.
    static func slide(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.8)
    }

    /// A "Weaker … matches" fold opening or closing: its rows fade while the rows below make room. None under Reduce
    /// Motion.
    static func fold(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.2)
    }

    /// A hover fill coming and going (`transition: background .12s`).
    static let hover = Animation.easeOut(duration: 0.12)

    /// A small status change in place: the status pill's words, a count.
    static func status(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.2)
    }

    /// The transition for something that pops in: scale and fade, or a fade alone under Reduce Motion.
    static func popTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .scale(scale: 0.8).combined(with: .opacity)
    }

    /// A row arriving in or leaving "Recent clips": 8 pt down from above while it fades, as `@keyframes slide`.
    static func rowTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .offset(y: -8).combined(with: .opacity)
    }
}
