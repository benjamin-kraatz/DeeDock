import CoreAI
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
/// its own (`default_prompt_name` is null). Images: an export's image encoder takes one fixed number of soft tokens
/// (280 in the stock export), and `CoreAIEmbeddings` resizes every picture to fill them. A second bundle whose encoder
/// takes 140 (`photoBundle`) embeds the pictures sized for 140, as llama.cpp does for photos; it can name the first
/// bundle's text programs (`../encoder.aimodel`), so Core AI prepares and caches them once.
///
/// `Embedder` is synchronous and Core AI is async, so each call blocks its thread until the model answers
/// (`blocking`). That's fine for a command-line bench and is not how a service would call it.
nonisolated final class CoreAIEmbedder: Embedder {
    private(set) var info: WorkerInfo
    private var model: QueuedEmbeddingModel?
    /// The 140-token image encoder's model, when a photo bundle was given.
    private var photoModel: QueuedEmbeddingModel?
    /// Texts Core AI cut at the bundle's limit, and the longest one's token count.
    private(set) var truncated = (count: 0, longest: 0, texts: 0)
    private let bundle: URL
    private let photoBundle: URL?
    /// Whether a program that fails on the Neural Engine may be prepared again once (`recover`).
    private let recovers: Bool
    private var recovered = false

    /// What a Core AI embedder reports for `bundle`, known without loading it: the bundle's compute precision and
    /// platform make it its own vector source, so its vectors never share an index with llama.cpp's.
    static func modelInfo(bundle: URL) -> WorkerInfo {
        let precision = (try? Self.precision(of: bundle)) ?? "unknown"
        return WorkerInfo(model: "google/embeddinggemma-2", revision: ModelFiles.revision,
                          runtime: "coreai-\(bundle.lastPathComponent)", dtype: precision, dim: Vectors.dimension,
                          textOnly: false, loadSeconds: nil)
    }

    /// Loads the bundle (and the photo bundle) and runs one text, so the text tower's programs are built before
    /// anything is timed.
    ///
    /// - Parameters:
    ///   - photoBundle: An export whose image encoder takes 140 soft tokens; pictures sized for 140 go to it.
    ///   - fresh: Deletes Core AI's prepared programs for every asset first, so they're prepared again.
    ///   - recovers: When a picture fails on the Neural Engine, deletes the prepared programs, loads again and retries
    ///     once.
    /// - Throws: Core AI's errors for a bundle that doesn't load.
    init(bundle: URL, photoBundle: URL? = nil, fresh: Bool = false, recovers: Bool = false) throws {
        let started = Date()
        self.bundle = bundle
        self.photoBundle = photoBundle
        self.recovers = recovers
        if fresh { Self.forgetPrepared([bundle] + [photoBundle].compactMap { $0 }) }
        (model, photoModel) = try Self.load(bundle: bundle, photoBundle: photoBundle)
        let known = Self.modelInfo(bundle: bundle)
        info = WorkerInfo(model: known.model, revision: known.revision, runtime: known.runtime, dtype: known.dtype,
                          dim: known.dim, textOnly: false, loadSeconds: Date().timeIntervalSince(started))
    }

    func embedTexts(_ texts: [String]) throws -> [[Float]] {
        guard !texts.isEmpty else { return [] }
        let model = try loaded()
        let embeddings = try Self.blocking { try await model.embed(texts: texts) }
        truncated.texts += embeddings.count
        for embedding in embeddings {
            if case .truncated(let tokens, _) = embedding.status {
                truncated.count += 1
                truncated.longest = max(truncated.longest, tokens)
            }
        }
        return embeddings.map(\.vector)
    }

    /// Reads each file as the indexer reads a picture (ImageIO, upright, at most 1536 px) and lets Core AI size it.
    /// A `budget` of 140 goes to the photo bundle when there is one; otherwise the main bundle's encoder takes it.
    func embedImages(_ paths: [String], budget: Int) throws -> [LookoutEmbedding] {
        let model = try loaded(budget: budget)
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
        try pictures.map { picture in
            let image = try Self.image(picture)
            return Self.embedding {
                do {
                    let model = try loaded(budget: picture.budget)
                    return try Self.blocking { try await model.embed(images: [image]) }[0].vector
                } catch where recovers && !recovered && "\(error)".contains("neural_engine") {
                    // A program prepared for another build of this binary fails to load (seen after every rebuild),
                    // and Core AI doesn't prepare it again by itself: drop the models, which pin the cache
                    // entries, delete the entries and load again.
                    recovered = true
                    let started = Date()
                    model = nil
                    photoModel = nil
                    Self.forgetPrepared([bundle] + [photoBundle].compactMap { $0 })
                    (model, photoModel) = try Self.load(bundle: bundle, photoBundle: photoBundle)
                    let model = try loaded(budget: picture.budget)
                    let vector = try Self.blocking { try await model.embed(images: [image]) }[0].vector
                    FileHandle.standardError.write(Data(String(
                        format: "recovered: prepared again in %.1f s after: %@\n",
                        Date().timeIntervalSince(started), "\(error)").utf8))
                    return vector
                }
            }
        }
    }

    func embedAudio(_ paths: [String]) throws -> [LookoutEmbedding] {
        throw WorkerError.failed("the Core AI bundle has no audio tower")
    }

    func close() {
        model = nil
        photoModel = nil
    }

    // MARK: Helpers

    /// Loads the bundle and the photo bundle, and runs one text, so the text tower is ready before anything is timed.
    private static func load(bundle: URL, photoBundle: URL?) throws -> (QueuedEmbeddingModel, QueuedEmbeddingModel?) {
        let model = try blocking { QueuedEmbeddingModel(try await CoreAIEmbeddingModel(resourcesAt: bundle)) }
        _ = try blocking { try await model.embed(texts: [Prompts.query("warm up")]) }
        let photoModel = try photoBundle.map { photoBundle in
            try blocking { QueuedEmbeddingModel(try await CoreAIEmbeddingModel(resourcesAt: photoBundle)) }
        }
        return (model, photoModel)
    }

    /// Deletes Core AI's prepared programs (every specialization) for each `.aimodel` the bundles name. An entry a
    /// loaded model still holds can't be deleted; that's reported and skipped.
    static func forgetPrepared(_ bundles: [URL]) {
        for bundle in bundles {
            guard let data = try? Data(contentsOf: bundle.appendingPathComponent("metadata.json")),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let assets = root["assets"] as? [String: String] else { continue }
            for (name, path) in assets.sorted(by: { $0.key < $1.key }) {
                do {
                    try AIModelCache.default.deleteEntries(for: bundle.appendingPathComponent(path))
                } catch {
                    FileHandle.standardError.write(Data("can't forget \(name): \(error)\n".utf8))
                }
            }
        }
    }

    private func loaded(budget: Int = 280) throws -> QueuedEmbeddingModel {
        guard let model else { throw WorkerError.failed("the Core AI model is closed") }
        return budget <= 140 ? photoModel ?? model : model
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
