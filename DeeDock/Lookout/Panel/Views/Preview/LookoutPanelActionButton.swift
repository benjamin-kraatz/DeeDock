import SwiftUI

/// One action in the preview pane (the mockup's `.act`): an icon, the title, its key at the trailing edge. The primary
/// one is filled with the accent color; Delete is red.
struct LookoutPanelActionButton: View {
    enum Role { case primary, normal, danger }

    let title: Text
    let symbol: String
    let key: String
    var role: Role = .normal
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 13))
                    .frame(width: 16, height: 16)
                    .accessibilityHidden(true)
                title
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(verbatim: key)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(role == .primary ? AnyShapeStyle(.white.opacity(0.75)) : AnyShapeStyle(.tertiary))
                    .accessibilityHidden(true)
            }
            .font(.system(size: 12.5))
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(background, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.lookoutPanelPress)
        .onHover { hovered = $0 }
        .animation(LookoutPanelMotion.hover, value: hovered)
    }

    private var foreground: Color {
        switch role {
        case .primary: .white
        case .normal: .primary
        case .danger: LookoutPanelStyle.danger
        }
    }

    private var background: Color {
        switch role {
        case .primary: hovered ? Color.accentColor.opacity(0.88) : Color.accentColor
        case .normal, .danger: hovered ? LookoutPanelStyle(scheme).chipHigh : .clear
        }
    }
}
