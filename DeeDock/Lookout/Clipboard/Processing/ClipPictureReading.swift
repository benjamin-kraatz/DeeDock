import CoreGraphics
import Foundation
import ImageIO

/// Reads a stored clip picture for OCR and for the picture encoder, off the main actor and off Swift's cooperative
/// pool (`LookoutBlockingWork`), on one serial utility queue: clip processing is background work and one picture at a
/// time is plenty.
nonisolated enum ClipPictureReading {
    private static let queue = DispatchQueue(label: "Lookout.ClipboardReading", qos: .utility)

    /// The text in the picture at `url` (`ScreenshotOCR`, Vision's accurate recognizer), lines joined with newlines;
    /// empty when there's none.
    ///
    /// - Throws: `QueryPicture.Failure.unreadable` when the file can't be decoded, or `CancellationError`.
    static func text(at url: URL) async throws -> String {
        try await LookoutBlockingWork.run(on: queue) { _ in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                throw QueryPicture.Failure.unreadable
            }
            return ScreenshotOCR.text(in: image)
        }
    }

    /// The picture at `url` sized for the picture encoder, as a screenshot or a photo (`QueryPicture.make`).
    ///
    /// - Throws: `QueryPicture.Failure`, or `CancellationError`.
    static func queryPicture(at url: URL, screenshot: Bool) async throws -> QueryPicture {
        try await LookoutBlockingWork.run(on: queue) { _ in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)
            else { throw QueryPicture.Failure.unreadable }
            return try QueryPicture.make(from: source, screenshot: screenshot)
        }
    }
}
