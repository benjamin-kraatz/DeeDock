import SwiftUI

/// What takes the Clipboard section's place while Clipboard is off (the mockup's `.promo`): what it does, that it's
/// off until turned on, and "Turn On…", which opens the opt-in sheet.
struct LookoutPanelClipboardPromo: View {
    let turnOn: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        HStack(spacing: 14) {
            Image(systemName: "list.clipboard")
                .font(.system(size: 18))
                .foregroundStyle(style.clip)
                .frame(width: 38, height: 38)
                .background(style.clipSoft, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(.lookoutPanelPromoTitle)
                    .font(.system(size: 13.5, weight: .semibold))
                Text(.lookoutPanelPromoMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(action: turnOn) {
                Text(.lookoutPanelTurnOnEllipsis)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background {
            shape.fill(LinearGradient(colors: [style.clipSoft, .clear], startPoint: .leading, endPoint: .trailing))
                .background(style.card, in: shape)
        }
        .overlay { shape.strokeBorder(style.strongLine, lineWidth: 0.5) }
        .padding(8)
    }
}
