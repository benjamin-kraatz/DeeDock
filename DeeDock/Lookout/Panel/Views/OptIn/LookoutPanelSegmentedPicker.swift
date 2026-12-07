import SwiftUI

/// A small segmented choice in the panel's own look (the mockup's `.seg`): a quiet track, each choice as wide as its
/// words, and the "on" fill gliding to the chosen one.
///
/// It stands in for the system's segmented control in the opt-in sheet, whose equal-width segments make "Bis zum
/// Entfernen" push the German sheet wider than it is. VoiceOver reads it as one picker: the choices are buttons, the
/// chosen one selected.
struct LookoutPanelSegmentedPicker<Value: Hashable>: View {
    let label: LocalizedStringResource
    let options: [Value]
    let selection: Value
    let title: (Value) -> LocalizedStringResource
    var reduceMotion = false
    let select: (Value) -> Void

    @Environment(\.colorScheme) private var scheme
    @Namespace private var thumb

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                LookoutPanelSegment(title: title(option), isSelected: option == selection, thumb: thumb) {
                    select(option)
                }
            }
        }
        .padding(2)
        .background(style.chip, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .animation(LookoutPanelMotion.selection(reduceMotion: reduceMotion), value: selection)
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label))
    }
}

/// One choice of the picker.
private struct LookoutPanelSegment: View {
    let title: LocalizedStringResource
    let isSelected: Bool
    let thumb: Namespace.ID
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        Button(action: action) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(isSelected || hovered ? .primary : .secondary)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background {
                    if isSelected {
                        shape.fill(style.chipHigh)
                            .overlay { shape.strokeBorder(style.strongLine, lineWidth: 0.5) }
                            .matchedGeometryEffect(id: "thumb", in: thumb)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.lookoutPanelPress)
        .onHover { hovered = $0 }
        .animation(LookoutPanelMotion.hover, value: hovered)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
