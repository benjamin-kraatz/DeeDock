import SwiftUI

/// Draws the Hub's solid surface behind `content`, edge to edge in the window, and applies the open
/// and close transitions.
///
/// The surface is opaque on purpose. Liquid Glass this size makes the window server blur everything
/// behind the window again whenever any of it changes, for as long as the Hub is open. Only the header
/// controls are glass (``HubHeaderGlass``). Content is clipped to the outline so scrolled rows never
/// cross the rounded corners.
struct HubWindowSurface<Content: View>: View {
    let state: HubShellState
    @ViewBuilder let content: Content

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubStyle.cornerRadius, style: .continuous)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(HubStyle.surface(colorScheme))
            .clipShape(shape)
            .overlay {
                shape.stroke(Color.primary.opacity(colorScheme == .dark ? 0.15 : 0.12), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
            .modifier(HubPresentationTransform(phase: state.phase, origin: state.transitionOrigin,
                                               edge: state.dockEdge, reduceMotion: state.reduceMotion))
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
