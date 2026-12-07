import AppKit
import ImageIO
import SwiftUI

/// A picture clip's picture: its thumbnail in a row and the chip, the stored picture in the preview. It's read and
/// decoded off the main actor once the view appears, at no more pixels than it's drawn with (`maxPixels`), and the read
/// is cancelled when the view goes or shows another clip. A screenshot decoded at full size on the main actor while
/// it's first drawn holds up the frame for tens of milliseconds. Until it's there (and in previews, which have no
/// files) a quiet placeholder with a photo glyph shows.
struct LookoutPanelClipPicture: View {
    let url: URL?
    /// Fill the frame (rows, the chip) or fit inside it (the preview).
    var fills = true
    var cornerRadius: CGFloat = 6
    /// The longest side to decode, in pixels: enough for the view's size on a Retina display.
    var maxPixels = 160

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
        // The previous picture stays while this one decodes, so switching clips doesn't flash the placeholder; one
        // that can't be decoded clears it rather than leaving the last clip's picture under this clip.
        let decoded = await Self.decode(url, maxPixels: maxPixels)
        guard !Task.isCancelled else { return }
        image = decoded.map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) }
    }

    /// Reads and decodes the picture at `url`, scaled down so its longer side is at most `maxPixels`. Decoded here,
    /// so drawing it later costs nothing more.
    @concurrent nonisolated private static func decode(_ url: URL, maxPixels: Int) async -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
