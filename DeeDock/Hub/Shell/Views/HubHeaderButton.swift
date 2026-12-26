import SwiftUI

/// A 34-point glass icon button in the Hub header, as tall as the search field beside it, with a hover
/// wash, press feedback, and a tooltip.
struct HubHeaderButton: View {
    let symbol: String
    let label: LocalizedStringResource
    var reduceTransparency = false
    let action: () -> Void

    @State private var hovered = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(hovered ? .primary : .secondary)
                .frame(width: 34, height: 34)
                .background(Color.primary.opacity(hovered ? (colorScheme == .dark ? 0.07 : 0.05) : 0),
                            in: shape)
                .background { HubHeaderGlass(shape: shape, reduceTransparency: reduceTransparency) }
                .contentShape(shape)
        }
        .buttonStyle(.hubPress(scale: 0.9))
        .onHover { hovered = $0 }
        .animation(.easeOut(duration: 0.15), value: hovered)
        .help(Text(label))
        .accessibilityLabel(Text(label))
    }
}

#Preview("Header button") {
    HubHeaderButton(symbol: "dock.arrow.down.rectangle", label: .hubMoveToDockHelp) {}
        .padding(24)
}
