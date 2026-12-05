import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A copied picture made ready to store: scaled, re-encoded as PNG, with its thumbnail. Made off the main actor.
nonisolated struct ClipPicture: Sendable {
    /// PNG, at most `ClipboardLimits.maximumStoredPictureSide` on its long side.
    let png: Data
    /// PNG, at most `ClipboardLimits.thumbnailSide` on its long side.
    let thumbnail: Data
    let width: Int
    let height: Int
    /// The copied bytes' SHA-256: the same picture copied again finds its clip.
    let hash: String

    /// Why a copied picture isn't kept.
    enum Failure: Error, Equatable {
        /// ImageIO can't read it, or it has no size.
        case unreadable
        /// More than `ClipboardLimits.maximumPicturePixels`: refused before decoding.
        case tooLarge
    }

    /// Where pictures are decoded and encoded: a serial queue at utility QoS, never Swift's cooperative pool
    /// (`LookoutBlockingWork`). Serial, so a burst of copied pictures never holds several decoded frames at once.
    private static let queue = DispatchQueue(label: "Lookout.ClipboardPictures", qos: .utility)

    /// Decodes, scales and re-encodes `data` on `queue`.
    ///
    /// - Throws: `Failure`, or `CancellationError`.
    static func make(from data: Data) async throws -> ClipPicture {
        try await LookoutBlockingWork.run(on: queue) { cancellation in
            let hash = ClipHash.picture(data)
            guard let source = CGImageSourceCreateWithData(data as CFData,
                                                           [kCGImageSourceShouldCache: false] as CFDictionary),
                  CGImageSourceGetCount(source) > 0,
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
                  let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue
            else { throw Failure.unreadable }
            guard fitsPixelCap(width: width, height: height) else {
                throw width > 0 && height > 0 ? Failure.tooLarge : Failure.unreadable
            }
            try cancellation.check()
            guard let stored = scaled(source, maxSide: ClipboardLimits.maximumStoredPictureSide),
                  let png = encodePNG(stored) else { throw Failure.unreadable }
            try cancellation.check()
            guard let small = scaled(source, maxSide: ClipboardLimits.thumbnailSide),
                  let thumbnail = encodePNG(small) else { throw Failure.unreadable }
            return ClipPicture(png: png, thumbnail: thumbnail, width: stored.width, height: stored.height, hash: hash)
        }
    }

    /// The picture bytes' `ClipHash` on `queue` (tens of MB hash in tens of milliseconds), so a picture copied again
    /// can move its clip to the top without being decoded.
    ///
    /// - Throws: `CancellationError`.
    static func hash(of data: Data) async throws -> String {
        try await LookoutBlockingWork.run(on: queue) { _ in ClipHash.picture(data) }
    }

    /// True when both sides are positive and their area is within `ClipboardLimits.maximumPicturePixels`.
    ///
    /// `height` is checked before the division: a zero height would trap, and multiplying two `Int`s each within
    /// range can overflow.
    static func fitsPixelCap(width: Int, height: Int) -> Bool {
        width > 0 && height > 0 && width <= ClipboardLimits.maximumPicturePixels / height
    }

    /// The first frame, upright, scaled down so its long side fits `maxSide` (never up).
    private static func scaled(_ source: CGImageSource, maxSide: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func encodePNG(_ image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output as CFMutableData,
                                                                 UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}

/// Content hashes that find a clip copied again. Kind-prefixed, so a text and a file list with the same words never
/// collide.
nonisolated enum ClipHash {
    static func text(_ text: String, kind: ClipKind) -> String {
        hex(Data((kind.rawValue + "\u{0}" + text).utf8))
    }

    static func picture(_ data: Data) -> String {
        var hasher = SHA256()
        hasher.update(data: Data("picture\u{0}".utf8))
        hasher.update(data: data)
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
