import AppKit
import SwiftUI

/// A picture clip's picture: its thumbnail in a row and the chip, the stored picture in the preview. It's read from
/// disk off the main actor once the view appears, and the read is cancelled when the view goes or shows another clip.
/// Until it's there (and in previews, which have no files) a quiet placeholder with a photo glyph shows.
struct LookoutPanelClipPicture: View {
    let url: URL?
    /// Fill the frame (rows, the chip) or fit inside it (the preview).
    var fills = true
    var cornerRadius: CGFloat = 6

    @Environment(\.colorScheme) private var scheme
    @State private var image: NSImage?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: fills ? .fill : .fit)
            } else {
                LinearGradient(colors: [LookoutPanelStyle(scheme).clipSoft, LookoutTheme(scheme).accentSoft],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: "photo")
                    .foregroundStyle(.secondary)
            }
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(LookoutPanelStyle(scheme).strongLine, lineWidth: 0.5) }
        .task(id: url) { await load() }
        .accessibilityHidden(true)
    }

    private func load() async {
        guard let url else { image = nil; return }
        // The bytes are read off the main actor; NSImage decodes them lazily when it's first drawn.
        let data = await Task.detached(priority: .userInitiated) { try? Data(contentsOf: url) }.value
        guard !Task.isCancelled else { return }
        image = data.flatMap(NSImage.init(data:))
    }
}
