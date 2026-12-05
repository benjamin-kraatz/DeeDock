import AppKit
import SwiftUI

/// A picture file's picture in the panel: a 44 × 32 thumbnail in a row, as picture clips have, or the whole picture
/// in the preview pane (the mockup's `.th` and `.pic`).
///
/// It's Quick Look's thumbnail from `HubThumbnailCache`, rendered off the main actor; the render is cancelled when
/// the view goes or shows another file. Until it's there, and in previews (`.typeOnly` icon source, which never
/// reads the file), a row shows a quiet placeholder and the preview the file's icon.
struct LookoutPanelFilePicture: View {
    enum Style {
        /// 44 × 32, filled.
        case row
        /// As wide as the pane, in the picture's own shape, at most `previewMaxHeight` tall.
        case preview
    }

    static let previewMaxHeight: CGFloat = 150

    let file: HubFileItem
    let style: Style

    @Environment(\.hubFilesIconSource) private var source
    @Environment(\.displayScale) private var scale
    @Environment(\.colorScheme) private var scheme
    @State private var picture: NSImage?

    var body: some View {
        Group {
            switch style {
            case .row: row
            case .preview: preview
            }
        }
        .animation(HubFilesMotion.quick, value: picture != nil)
        .task(id: key) { await load() }
        .accessibilityHidden(true)
    }

    private var row: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return ZStack {
            if let picture {
                Image(nsImage: picture)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .transition(.opacity)
            } else {
                LookoutTheme(scheme).accentSoft
                Image(systemName: "photo")
                    .font(.system(size: 13))
                    .foregroundStyle(LookoutTheme(scheme).accent)
            }
        }
        .frame(width: 44, height: 32)
        .clipShape(shape)
        .overlay { shape.strokeBorder(LookoutPanelStyle(scheme).strongLine, lineWidth: 0.5) }
    }

    @ViewBuilder private var preview: some View {
        if let picture {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            let size = LookoutPanelStyle.previewPictureSize(
                aspectRatio: picture.size.height > 0 ? picture.size.width / picture.size.height : 0,
                maxHeight: Self.previewMaxHeight)
            Image(nsImage: picture)
                .resizable()
                .interpolation(.high)
                .frame(width: size.width, height: size.height)
                .clipShape(shape)
                .overlay { shape.strokeBorder(LookoutPanelStyle(scheme).strongLine, lineWidth: 0.5) }
                .shadow(color: .black.opacity(0.2), radius: 9, y: 6)
                .frame(maxWidth: .infinity)
                .transition(.opacity)
        } else {
            HubFilesItemIcon(item: file, size: 72)
                .frame(maxWidth: .infinity, minHeight: 110)
        }
    }

    /// The points to ask Quick Look for: enough to fill a row's thumbnail crisply, or the pane's width.
    private var requestSize: CGSize {
        switch style {
        case .row: CGSize(width: 64, height: 64)
        case .preview: CGSize(width: LookoutPanelStyle.previewWidth, height: LookoutPanelStyle.previewWidth)
        }
    }

    private var key: String? {
        guard source == .live, !file.isDirectory else { return nil }
        return "\(file.url.path)|\(file.modified?.timeIntervalSince1970 ?? 0)|\(style)"
    }

    private func load() async {
        guard key != nil else { picture = nil; return }
        let cache = HubThumbnailCache.shared
        let image = await cache.thumbnail(for: file.url, size: requestSize, scale: scale, modified: file.modified)
        guard !Task.isCancelled else { return }
        // The cache answers with the workspace icon itself when Quick Look can't render: keep the placeholder then.
        picture = image === cache.icon(for: file.url) ? nil : image
    }
}
