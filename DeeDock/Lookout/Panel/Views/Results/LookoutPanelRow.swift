import SwiftUI

/// One row of the panel's list around its content: the selection highlight that moves from row to row (one matched
/// geometry shared by the list), a quiet hover, click to select, double-click for the primary action, and the row's
/// VoiceOver label and actions.
struct LookoutPanelRow<Content: View>: View {
    let isSelected: Bool
    let highlight: Namespace.ID
    let accessibilityLabel: String
    let actions: [LookoutPanelRowAction]
    let select: () -> Void
    let activate: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let _ = LookoutPanelPerf.countBody(.row)
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: LookoutPanelStyle.rowCornerRadius, style: .continuous)
        HStack(spacing: 11) { content }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    shape.fill(style.selection)
                        .overlay { shape.strokeBorder(style.selectionLine, lineWidth: 0.5) }
                        .matchedGeometryEffect(id: "selection", in: highlight)
                } else if hovered {
                    shape.fill(style.card)
                }
            }
            .contentShape(shape)
            .onHover { hovered = $0 }
            .animation(LookoutPanelMotion.hover, value: hovered)
            .onTapGesture(count: 2, perform: activate)
            .simultaneousGesture(TapGesture().onEnded(select))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: accessibilityLabel))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(.default, activate)
            .accessibilityActions {
                ForEach(actions.indices, id: \.self) { index in
                    Button(action: actions[index].perform) { Text(actions[index].title) }
                }
            }
    }
}

/// A named action VoiceOver offers on a row (Copy, Pin, Delete, Show in Finder…).
struct LookoutPanelRowAction {
    let title: LocalizedStringResource
    let perform: () -> Void
}
