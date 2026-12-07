import SwiftUI
import UniformTypeIdentifiers

/// A file's icon in a panel row. A new search can bring dozens of files the panel hasn't shown yet, and reading each
/// one's icon from the disk while the list draws would hold up the frame (and the keystroke behind it). So the row
/// shows the icon at once when it's cached, else the generic icon for the file's type, and reads the file's own icon
/// off the main actor (`HubThumbnailCache.loadIcon`). Previews (`.typeOnly`) only ever show the type's icon.
struct LookoutPanelFileIcon: View {
    let file: HubFileItem
    let size: CGFloat

    @Environment(\.hubFilesIconSource) private var source
    @State private var loaded: NSImage?

    var body: some View {
        Image(nsImage: loaded ?? placeholder)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .task(id: file.url) { await load() }
            .accessibilityHidden(true)
    }

    /// The cached icon, or the type's icon, which the workspace keeps per type.
    private var placeholder: NSImage {
        if source == .live, let cached = HubThumbnailCache.shared.cachedIcon(for: file.url) { return cached }
        return NSWorkspace.shared.icon(for: file.isDirectory ? .folder : file.contentType ?? .data)
    }

    private func load() async {
        guard source == .live else { loaded = nil; return }
        if let cached = HubThumbnailCache.shared.cachedIcon(for: file.url) { loaded = cached; return }
        loaded = nil
        let image = await HubThumbnailCache.shared.loadIcon(for: file.url)
        guard !Task.isCancelled else { return }
        loaded = image
    }
}
