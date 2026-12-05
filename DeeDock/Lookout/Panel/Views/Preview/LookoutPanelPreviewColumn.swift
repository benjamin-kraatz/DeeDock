import SwiftUI

/// How a preview fills the pane: what the selection is on top, its actions at the bottom (the mockup's
/// `margin-top: auto`).
///
/// The actions stay in view, because they're what the pane is for. What's above them scrolls when it's taller than
/// the room left (a picture with the text read in it and its details), and fades out at the bottom edge so more is
/// visibly there. On a pane too short even for that, everything scrolls together, actions last, as in the mockup.
struct LookoutPanelPreviewColumn<Info: View, Actions: View>: View {
    @ViewBuilder let info: Info
    @ViewBuilder let actions: Actions

    /// Below this height the pane can't keep the actions pinned and still show the selection.
    private static var compactHeight: CGFloat { 300 }
    /// The soft edge above the actions, and the room the content keeps for it.
    private static var fade: CGFloat { 14 }
    /// The pane's side padding: a picture's shadow may reach into it.
    private static var bleed: CGFloat { LookoutPanelStyle.previewPadding }

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.height < Self.compactHeight {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        info
                        Spacer(minLength: 0)
                        actions
                    }
                    .frame(minHeight: proxy.size.height, alignment: .top)
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) { info }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, Self.fade)
                    }
                    .scrollIndicators(.never)
                    .scrollBounceBehavior(.basedOnSize)
                    // Shadows may spill sideways into the pane's padding; the mask ends the content at the top
                    // and fades it out above the actions.
                    .scrollClipDisabled()
                    .mask {
                        VStack(spacing: 0) {
                            Rectangle()
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: Self.fade)
                        }
                        .padding(.horizontal, -Self.bleed)
                    }
                    .padding(.bottom, 4)
                    actions
                }
            }
        }
    }
}
