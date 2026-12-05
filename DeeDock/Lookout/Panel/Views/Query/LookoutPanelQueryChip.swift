import SwiftUI

/// "Search with this" in the field (the mockup's `.qchip`): the picture and "Like this picture", or the clip's or
/// file's icon and "≈ first line", with ✕ to take it out. Purple for a clip, Lookout's blue for a file.
struct LookoutPanelQueryChip: View {
    let chip: LookoutPanelChip
    let remove: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var hoversRemove = false

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        HStack(spacing: 7) {
            visual
                .frame(width: 24, height: 24)
            label
                .font(.system(size: 12.5))
                .lineLimit(1)
                .truncationMode(.tail)
            Button(action: remove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, height: 16)
                    .background(hoversRemove ? style.chipHigh : .clear, in: Circle())
            }
            .buttonStyle(.lookoutPanelPress)
            .onHover { hoversRemove = $0 }
            .animation(LookoutPanelMotion.hover, value: hoversRemove)
            .accessibilityLabel(Text(.lookoutPanelChipRemove))
        }
        .padding(.leading, 5)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
        .frame(maxWidth: 330, alignment: .leading)
        .background(isFile ? LookoutTheme(scheme).accentSoft : style.clipSoft,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(style.strongLine, lineWidth: 0.5) }
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .contain)
    }

    private var isFile: Bool {
        if case .file = chip { return true }
        return false
    }

    @ViewBuilder private var visual: some View {
        switch chip {
        case .clip(let clip) where clip.kind == .picture:
            LookoutPanelClipPicture(url: clip.thumbnailURL, cornerRadius: 5)
        case .clip(let clip):
            LookoutPanelClipIcon(clip: clip, size: 24)
        case .file(let item, _, _):
            HubFilesItemIcon(item: item, size: 22)
        }
    }

    private var label: Text {
        chip.isPicture ? Text(.lookoutPanelChipPicture) : Text(verbatim: "≈ " + chip.firstLine)
    }
}
