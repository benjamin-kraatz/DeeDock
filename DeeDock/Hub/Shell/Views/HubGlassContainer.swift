import SwiftUI

/// Draws the Hub's glass around `content`, edge to edge in the window, and applies the open and
/// close transitions.
///
/// The glass is native Liquid Glass. A tint of the window background color keeps content readable
/// over any backdrop unless Settings turns it off; Reduce Transparency swaps the glass for that
/// color at full opacity. Content is clipped to the outline so scrolled rows never cross the
/// rounded corners.
struct HubGlassContainer<Content: View>: View {
    let state: HubShellState
    @ViewBuilder let content: Content

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubStyle.cornerRadius, style: .continuous)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipShape(shape)
            .modifier(HubGlassMaterial(shape: shape, opaque: state.reduceTransparency, tinted: state.glassTint,
                                       increaseContrast: state.increaseContrast))
            .overlay {
                shape.stroke(Color.primary.opacity(colorScheme == .dark ? 0.15 : 0.12), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .modifier(HubPresentationTransform(phase: state.phase, origin: state.transitionOrigin,
                                               edge: state.dockEdge, reduceMotion: state.reduceMotion))
    }
}

/// Liquid Glass, tinted unless `tinted` is off, or an opaque fill under Reduce Transparency.
///
/// The tint is the opaque fill's color at ``HubStyle/glassTintOpacity(dark:increaseContrast:)``,
/// so it moves the glass partway toward the Reduce Transparency look. It is drawn in the window's
/// backing, between the glass the window server composites and the content. It is a fill rather
/// than `Glass.tint(_:)`, which Apple describes as tones mapped to the brightness of whatever is
/// underneath: that follows the backdrop, and the tint has to even it out. Switching it in Settings
/// fades it rather than cutting, because the Hub can stay open beside Settings.
///
/// Both cases keep one view structure: Reduce Transparency raises the fill to full opacity and
/// sets the glass to `.identity`. Branching between two modifier chains instead would give the
/// content a new identity when the option changes with the Hub open, and SwiftUI would rebuild it,
/// dropping focus and scroll positions.
private struct HubGlassMaterial: ViewModifier {
    let shape: RoundedRectangle
    let opaque: Bool
    let tinted: Bool
    let increaseContrast: Bool

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background {
                shape.fill(Color(nsColor: .windowBackgroundColor).opacity(fillOpacity))
                    .animation(.easeInOut(duration: 0.25), value: tinted)
            }
            .glassEffect(opaque ? .identity : .regular, in: shape)
    }

    private var fillOpacity: Double {
        if opaque { return 1 }
        guard tinted else { return 0 }
        return HubStyle.glassTintOpacity(dark: colorScheme == .dark, increaseContrast: increaseContrast)
    }
}

/// The open and close poses.
///
/// Opening springs from 90 % scale, 14 points toward the dock and blurred, to rest, scaling about
/// `origin` so the Hub grows out of its tile. Closing eases to 94 % and 10 points toward the dock.
/// `HubPanelController` fades the window along with both; under Reduce Motion that fade is all there is.
private struct HubPresentationTransform: ViewModifier {
    let phase: HubPresentationPhase
    let origin: UnitPoint
    let edge: DockEdge
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let (scale, distance, blur): (CGFloat, CGFloat, CGFloat) = switch phase {
        case _ where reduceMotion: (1, 0, 0)
        case .entering: (HubStyle.openStartScale, 14, 6)
        case .shown: (1, 0, 0)
        case .leaving: (0.94, 10, 0)
        }
        return content
            .scaleEffect(scale, anchor: origin)
            .offset(Self.offset(toward: edge, distance: distance))
            .blur(radius: blur)
    }

    private static func offset(toward edge: DockEdge, distance: CGFloat) -> CGSize {
        switch edge {
        case .bottom: CGSize(width: 0, height: distance)
        case .top: CGSize(width: 0, height: -distance)
        case .left: CGSize(width: -distance, height: 0)
        case .right: CGSize(width: distance, height: 0)
        }
    }
}
