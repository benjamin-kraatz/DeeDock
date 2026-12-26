import SwiftUI

/// What the header's controls do. The coordinator supplies real actions; previews pass no-ops.
struct HubHeaderActions {
    /// A click on a switcher segment.
    var select: (HubTab) -> Void
    /// Puts a moved window back at its default place above the dock.
    var moveToDock: () -> Void
}

/// The 58-point header: wordmark, tab switcher, and search field, plus a way back to the dock once
/// the window was moved.
///
/// Laid out like the mockup's three-column grid: the switcher stays centered however wide the
/// sides are. The leading side leaves room for the window's traffic lights, which
/// `HubPanelController` places on the header, and the header doubles as the title bar: dragging
/// anywhere on it that is not a control moves the window.
struct HubHeaderView: View {
    let state: HubShellState
    @Binding var query: String
    let prompt: LocalizedStringResource
    let actions: HubHeaderActions
    /// The visible tab's additions to the search field (`HubSearchExtras`).
    var extras: (any HubSearchExtras)?

    /// Width the window's traffic lights take before the wordmark: three 12-point lights
    /// with 8-point gaps, then the mockup's 4 + 12 points of spacing.
    private static let trafficLightsWidth: CGFloat = 68

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 0) {
                Color.clear.frame(width: Self.trafficLightsWidth, height: 1)
                    .accessibilityHidden(true)
                HubWordmark()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HubTabSwitcher(selection: state.tab, reduceMotion: state.reduceMotion,
                           reduceTransparency: state.reduceTransparency, select: actions.select)

            HStack(spacing: 6) {
                if state.isMoved {
                    HubHeaderButton(symbol: "dock.arrow.down.rectangle", label: .hubMoveToDockHelp,
                                    reduceTransparency: state.reduceTransparency, action: actions.moveToDock)
                        .transition(state.reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.8)))
                }
                HubSearchField(query: $query, prompt: prompt, state: state, extras: extras)
            }
            .animation(.easeOut(duration: 0.18), value: state.isMoved)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.leading, 20)
        .padding(.trailing, 14)
        .frame(height: HubStyle.headerHeight)
        .contentShape(.rect)
        // Controls keep their own clicks: a child's gesture wins over this one. The wordmark and
        // the empty header space move the window, as the mockup's header does.
        .gesture(WindowDragGesture())
    }
}

/// The DOKK logotype in the header: heavy, slightly tracked, in the primary text color.
private struct HubWordmark: View {
    var body: some View {
        Text(.appName)
            .font(.system(size: 21, weight: .heavy))
            .tracking(21 * 0.06)
            .foregroundStyle(.primary)
            .lineLimit(1)
            .fixedSize()
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Header") {
    @Previewable @State var query = ""
    HubHeaderView(state: .preview(tab: .apps), query: $query, prompt: .hubTabApps,
                  actions: HubHeaderActions(select: { _ in }, moveToDock: {}))
        .frame(width: 1180)
}

#Preview("Header, moved, narrowest") {
    @Previewable @State var query = "Notes"
    HubHeaderView(state: .preview(tab: .files, moved: true), query: $query, prompt: .hubTabFiles,
                  actions: HubHeaderActions(select: { _ in }, moveToDock: {}))
        .frame(width: HubStyle.minimumSize.width)
}
