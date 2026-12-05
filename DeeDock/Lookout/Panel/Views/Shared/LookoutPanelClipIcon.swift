import SwiftUI

/// A text clip's icon in its soft purple well (the mockup's `.ic.clip`): lines for text, a link, brackets for code,
/// stacked pages for copied files.
struct LookoutPanelClipIcon: View {
    let clip: ClipSummary
    var size: CGFloat = 32

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: size / 4, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: size * 0.47, weight: .medium))
            .foregroundStyle(style.clip)
            .frame(width: size, height: size)
            .background(style.clipSoft, in: shape)
            .overlay { shape.strokeBorder(style.line, lineWidth: 0.5) }
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch clip.kind {
        case .files: "doc.on.doc"
        case .picture: "photo"
        case .text:
            if LookoutPanelClipText.isLink(clip.preview) { "link" }
            else if LookoutPanelClipText.looksLikeCode(clip.preview) { "chevron.left.forwardslash.chevron.right" }
            else { "text.alignleft" }
        }
    }
}
