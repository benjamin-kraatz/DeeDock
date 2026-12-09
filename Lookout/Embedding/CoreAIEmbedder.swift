import CoreGraphics
import Foundation
import ImageIO

/// EmbeddingGemma 2 on Apple's Core AI runtime, on the Neural Engine (`CoreAIRuntime`, `CoreAIModels`): the runtime
/// both services use when a Core AI bundle is in their models folder, in place of `LlamaEmbedder`.
///
/// DEE-179 measured it against llama.cpp: about 420 MB with every model loaded against 975 MB, documents twice as fast
/// at a seventh of the energy, and vectors at cosine ≥ 0.9998 for every kind of input, with the same eval score. So it
/// reports llama.cpp's vector source, and an index made with either runtime serves the other.
///
/// Texts go in framed by `Prompts`, as for llama.cpp (the bundle adds no prompt of its own). Pictures sized for 140
/// soft tokens (photos) go to the photo encoder, all others to the 280-token one. Audio isn't in the bundle.
nonisolated final class CoreAIEmbedder: Embedder {
    /// What a Core AI embedder reports. `vectorSource` is llama.cpp's: the two runtimes' vectors are one space.
    static let modelInfo = WorkerInfo(model: "google/embeddinggemma-2", revision: ModelFiles.revision,
                                      runtime: "coreai-neural-engine", dtype: "float16", dim: Vectors.dimension,
                                      textOnly: false, loadSeconds: nil,
                                      space: LlamaEmbedder.modelInfo.vectorSource)

    private(set) var info: WorkerInfo
    private let runtime: CoreAIRuntime

    /// Texts Core AI cut at 2,048 tokens, the longest one's token count, and all texts embedded.
    var truncated: (count: Int, longest: Int, texts: Int) { runtime.truncated }

    /// Loads the bundle and prepares its text models; the first time ever (and after an OS update) that takes about
    /// 95 s, then about a second.
    ///
    /// - Parameters:
    ///   - priority: The priority Core AI's work runs at: user-initiated for queries, utility for indexing.
    /// - Throws: Core AI's errors for a bundle that doesn't load.
    init(models: CoreAIModels, priority: TaskPriority) throws {
        let started = Date()
        runtime = try CoreAIRuntime(models: models, priority: priority)
        let known = Self.modelInfo
        info = WorkerInfo(model: known.model, revision: known.revision, runtime: known.runtime, dtype: known.dtype,
                          dim: known.dim, textOnly: false, loadSeconds: Date().timeIntervalSince(started),
                          space: known.space)
    }

    func embedTexts(_ texts: [String]) throws -> [[Float]] {
        try runtime.embed(texts: texts)
    }

    /// Reads each file as the indexer reads a picture (ImageIO, upright, at most 1536 px) and lets Core AI size it for
    /// the encoder `budget` picks.
    func embedImages(_ paths: [String], budget: Int) throws -> [Embedding] {
        paths.map { path in
            Self.embedding {
                guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, Self.thumbnailOptions as CFDictionary)
                else { throw WorkerError.failed("can't read \(path)") }
                return try runtime.embed(image: image, photo: budget <= Self.photoBudget)
            }
        }
    }

    func embedPictures(_ pictures: [QueryPicture]) throws -> [Embedding] {
        pictures.map { picture in
            Self.embedding {
                try runtime.embed(image: try Self.image(picture), photo: picture.budget <= Self.photoBudget)
            }
        }
    }

    func embedAudio(_ paths: [String]) throws -> [Embedding] {
        throw WorkerError.failed("the Core AI bundle has no audio encoder")
    }

    func close() {
        runtime.close()
    }

    // MARK: Helpers

    /// The photo encoder's budget; larger budgets go to the 280-token encoder.
    private static let photoBudget = 140

    private static let thumbnailOptions: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 1536,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
    ]

    /// One input's vector, or why it has none, as `LlamaEmbedder` reports it.
    private static func embedding(_ make: () throws -> [Float]) -> Embedding {
        do {
            return Embedding(vector: try make(), error: nil)
        } catch {
            return Embedding(vector: nil, error: String("\(error)".prefix(300)))
        }
    }

    /// A sized picture's packed RGB as a CGImage in sRGB, which `CoreAIEmbeddings` decodes without converting.
    static func image(_ picture: QueryPicture) throws -> CGImage {
        guard let provider = CGDataProvider(data: picture.pixels as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: picture.width, height: picture.height, bitsPerComponent: 8, bitsPerPixel: 24,
                                  bytesPerRow: picture.width * 3, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw WorkerError.failed("can't make an image of a \(picture.width)×\(picture.height) picture") }
        return image
    }
}
