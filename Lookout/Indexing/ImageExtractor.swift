// Adapted from DigUp (MIT, © 2026 Abdur Rahim) — https://github.com/ARahim3/DigUp

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Turns any image ImageIO reads (HEIC, RAW, WebP, TIFF, GIF and the rest) into the packed RGB pixels the encoder
/// takes, sized for its token budget (`QueryPicture`, `ImageSizing`), the same way a picture to search with is sized.
/// PDF pages still go through `write` and a PNG in the scratch folder (`PDFExtractor`).
nonisolated enum ImageExtractor {
    /// The pixels for the model, and what the index keeps about the original.
    struct Prepared: Sendable {
        let picture: QueryPicture
        /// The original's pixels.
        let width: Int
        let height: Int
        /// EXIF DateTimeOriginal, as written by the camera.
        let taken: String?
    }

    /// An image source over a file's bytes, read from the descriptor `QueuedFileGate` checked. The file's extension
    /// is ImageIO's hint for formats it can't tell from the bytes alone, as it is when ImageIO opens a path.
    ///
    /// - Throws: `ExtractError.unreadable`.
    static func source(_ data: Data, fileExtension: String) throws -> CGImageSource {
        var options: [CFString: Any] = [kCGImageSourceShouldCache: false]
        if let type = UTType(filenameExtension: fileExtension) { options[kCGImageSourceTypeIdentifierHint] = type.identifier }
        guard let source = CGImageSourceCreateWithData(data as CFData, options as CFDictionary)
        else { throw ExtractError.unreadable("not an image") }
        return source
    }

    /// Decodes and sizes the image for the model, in memory. ImageIO decodes straight to the thumbnail size, so a 48 MP
    /// photo never gets decoded at full resolution. Orientation is applied, so the model sees the picture upright.
    ///
    /// This runs on the preparation thread, one batch ahead of the model (`Indexer.process`), so the decode and the
    /// bicubic resize overlap embedding instead of running before it on the indexing thread. Until 2026-12 the
    /// thumbnail went to a PNG (screenshots) or a JPEG at 0.9 (photos) that mtmd decoded again. An ordinary 8-bit RGB
    /// screenshot comes out with the same pixels; a photo now skips that JPEG, as a picture searched with always has.
    /// Grey, 16-bit and transparent images can differ by a step of rounding, which isn't worth embedding everything
    /// again for (`LlamaEmbedder.vectorVersion` stays).
    ///
    /// - Parameter budget: The soft tokens the picture fills (`IndexOptions.photoBudget`, `screenshotBudget`).
    /// - Throws: `ExtractError.tooSmall` when the longer side is under `minSide`, `unreadable` otherwise.
    static func prepare(_ source: CGImageSource, maxPixel: Int, minSide: Int, budget: Int) throws -> Prepared {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        guard max(width, height) >= minSide else { throw ExtractError.tooSmall(width, height) }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw ExtractError.unreadable("can't decode image") }
        let picture: QueryPicture
        do {
            picture = try QueryPicture.make(from: thumbnail, budget: budget)
        } catch QueryPicture.Failure.tooThin {
            throw ExtractError.unreadable("image too thin to embed")
        } catch {
            throw ExtractError.unreadable("can't decode image")
        }
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        return Prepared(picture: picture, width: width, height: height,
                        taken: exif?[kCGImagePropertyExifDateTimeOriginal] as? String)
    }

    /// The image at full resolution (for OCR, where small UI text matters).
    static func fullImage(_ source: CGImageSource) -> CGImage? {
        CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// Encodes `image` as PNG (PDF pages: sharp text) or JPEG at 0.9.
    static func write(_ image: CGImage, to url: URL, png: Bool) throws {
        let type = (png ? UTType.png : UTType.jpeg).identifier as CFString
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type, 1, nil)
        else { throw ExtractError.unreadable("can't write \(url.lastPathComponent)") }
        let properties = png ? nil : [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary
        CGImageDestinationAddImage(destination, image, properties)
        guard CGImageDestinationFinalize(destination) else { throw ExtractError.unreadable("can't encode image") }
    }
}
