import CoreAIEmbeddings
import CoreGraphics
import Foundation
import ImageIO

/// Lookout's `Embedding`; `CoreAIEmbeddings` has a type of the same name.
typealias LookoutEmbedding = LookoutBench.Embedding

/// EmbeddingGemma 2 on Apple's Core AI runtime (`apple/coreai-models`' `CoreAIEmbeddings`), behind the same `Embedder`
/// seam as `LlamaEmbedder`, so `LookoutBench` can index, search and time either runtime. A spike: only the bench links
/// it, and neither service nor the app does.
///
/// The bundle is one that `coreai.embedding.export embeddinggemma-2` wrote (macOS GPU in bfloat16 or float32, or the
/// iOS Neural Engine bundle). Texts go in framed by `Prompts` as they do for llama.cpp; the bundle adds no prompt of
/// its own (`default_prompt_name` is null). Images: the bundle's encoder always takes 280 soft tokens (2,520 patches),
/// and `CoreAIEmbeddings` resizes every picture to fill them, so a picture's budget doesn't change its cost here.
///
/// `Embedder` is synchronous and Core AI is async, so each call blocks its thread until the model answers
/// (`blocking`). That's fine for a command-line bench and is not how a service would call it.
nonisolated final class CoreAIEmbedder: Embedder {
    private(set) var info: WorkerInfo
    private var model: QueuedEmbeddingModel?

    /// What a Core AI embedder reports for `bundle`, known without loading it: the bundle's compute precision and
    /// platform make it its own vector source, so its vectors never share an index with llama.cpp's.
    static func modelInfo(bundle: URL) -> WorkerInfo {
        let precision = (try? Self.precision(of: bundle)) ?? "unknown"
        return WorkerInfo(model: "google/embeddinggemma-2", revision: ModelFiles.revision,
                          runtime: "coreai-\(bundle.lastPathComponent)", dtype: precision, dim: Vectors.dimension,
                          textOnly: false, loadSeconds: nil)
    }

    /// Loads the bundle and runs one text, so the text tower's programs are built before anything is timed.
    ///
    /// - Throws: Core AI's errors for a bundle that doesn't load.
    init(bundle: URL) throws {
        let started = Date()
        let model = try Self.blocking { QueuedEmbeddingModel(try await CoreAIEmbeddingModel(resourcesAt: bundle)) }
        _ = try Self.blocking { try await model.embed(texts: [Prompts.query("warm up")]) }
        self.model = model
        let known = Self.modelInfo(bundle: bundle)
        info = WorkerInfo(model: known.model, revision: known.revision, runtime: known.runtime, dtype: known.dtype,
                          dim: known.dim, textOnly: false, loadSeconds: Date().timeIntervalSince(started))
    }

    func embedTexts(_ texts: [String]) throws -> [[Float]] {
        guard !texts.isEmpty else { return [] }
        let model = try loaded()
        return try Self.blocking { try await model.embed(texts: texts) }.map(\.vector)
    }

    /// Reads each file as the indexer reads a picture (ImageIO, upright, at most 1536 px) and lets Core AI size it.
    /// `budget` is ignored: the bundle's encoder takes 280 soft tokens whatever the picture.
    func embedImages(_ paths: [String], budget: Int) throws -> [LookoutEmbedding] {
        let model = try loaded()
        return paths.map { path in
            Self.embedding {
                guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, Self.thumbnailOptions as CFDictionary)
                else { throw BenchFailure("can't read \(path)") }
                return try Self.blocking { try await model.embed(images: [image]) }[0].vector
            }
        }
    }

    func embedPictures(_ pictures: [QueryPicture]) throws -> [LookoutEmbedding] {
        let model = try loaded()
        return pictures.map { picture in
            Self.embedding {
                let image = try Self.image(picture)
                return try Self.blocking { try await model.embed(images: [image]) }[0].vector
            }
        }
    }

    func embedAudio(_ paths: [String]) throws -> [LookoutEmbedding] {
        throw WorkerError.failed("the Core AI bundle has no audio tower")
    }

    func close() {
        model = nil
    }

    // MARK: Helpers

    private func loaded() throws -> QueuedEmbeddingModel {
        guard let model else { throw WorkerError.failed("the Core AI model is closed") }
        return model
    }

    private static let thumbnailOptions: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 1536,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
    ]

    /// One input's vector, or why it has none, as `LlamaEmbedder` reports it.
    private static func embedding(_ make: () throws -> [Float]) -> LookoutEmbedding {
        do {
            return LookoutEmbedding(vector: try make(), error: nil)
        } catch {
            return LookoutEmbedding(vector: nil, error: String("\(error)".prefix(300)))
        }
    }

    /// A sized picture's packed RGB as a CGImage in sRGB, which `CoreAIEmbeddings` decodes without converting.
    static func image(_ picture: QueryPicture) throws -> CGImage {
        guard let provider = CGDataProvider(data: picture.pixels as CFData),
              let image = CGImage(width: picture.width, height: picture.height, bitsPerComponent: 8, bitsPerPixel: 24,
                                  bytesPerRow: picture.width * 3, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw BenchFailure("can't make an image of a \(picture.width)×\(picture.height) picture") }
        return image
    }

    /// The bundle's `compute_precision` from its `metadata.json`.
    private static func precision(of bundle: URL) throws -> String {
        let data = try Data(contentsOf: bundle.appendingPathComponent("metadata.json"))
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let embedding = root?["embedding"] as? [String: Any]
        return embedding?["compute_precision"] as? String ?? "unknown"
    }

    /// Runs `work` on the concurrent pool and blocks this thread until it's done.
    static func blocking<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) throws -> T {
        let box = ResultBox<T>()
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            do { box.result = .success(try await work()) } catch { box.result = .failure(error) }
            done.signal()
        }
        done.wait()
        return try box.result!.get()
    }

    /// The result `blocking` hands from the task to the waiting thread; the semaphore orders the write and the read.
    private final class ResultBox<T>: @unchecked Sendable {
        var result: Result<T, Error>?
    }
}
