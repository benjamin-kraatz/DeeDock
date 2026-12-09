import CoreAI
import CoreAIEmbeddings
import CoreGraphics
import Foundation

/// The two Core AI models a `CoreAIModels` bundle loads into, behind a synchronous interface for `CoreAIEmbedder`.
///
/// This is the only file that imports `CoreAIEmbeddings`: the package has an `Embedding` type of its own, which would
/// make Lookout's `Embedding` ambiguous in any file that sees both.
///
/// **Preparation.** On first use, Core AI prepares (specializes) each model for this Mac's Neural Engine and keeps the
/// result in a cache (`cache`). The first time takes about 95 s for the text models and 20–40 s for each image encoder;
/// later loads take about a second. OS updates always clear the cache, and so can low storage. Both services name
/// the same app group in their Info.plist (`LookoutAppGroup`, from `LookoutService.xcconfig`), so they share one
/// prepared copy (about 1.1 GB) in the group's container; without that entitlement (the bench) it's the process's own
/// default cache. A prepared model only loads for the code signature that prepared it: a build signed differently fails
/// on the Neural Engine with a generic error, and Core AI doesn't prepare it again by itself. So a call that fails
/// on the Neural Engine drops the models, deletes their cache entries (`AIModelCache.deleteEntries(for:)`), loads
/// again and retries, once per runtime.
///
/// **Threads.** Core AI is async; each call blocks the caller's thread until the model answers (`blocking`). The
/// services call from their own serial dispatch queues, never from the main thread or a Swift concurrency task.
/// One call at a time, as `Embedder` requires.
nonisolated final class CoreAIRuntime {
    let models: CoreAIModels
    /// Texts Core AI cut at the bundle's token limit (2,048), the longest one's token count, and all texts embedded.
    private(set) var truncated = (count: 0, longest: 0, texts: 0)
    private let priority: TaskPriority
    private var main: QueuedEmbeddingModel?
    private var photos: QueuedEmbeddingModel?
    private var recovered = false

    /// Loads both bundles (reading their metadata and tokenizer; each tower's models load on first use) and runs one
    /// text, so the text models are prepared before anything else waits for them.
    ///
    /// - Parameter priority: The priority of the tasks that run the models.
    /// - Throws: Core AI's errors for a bundle that doesn't load.
    init(models: CoreAIModels, priority: TaskPriority) throws {
        self.models = models
        self.priority = priority
        try withRecovery { try load() }
    }

    /// One L2-normalized vector per text, in order. A text past 2,048 tokens is cut, as llama.cpp cuts it.
    func embed(texts: [String]) throws -> [[Float]] {
        guard !texts.isEmpty else { return [] }
        let embeddings = try withRecovery {
            let model = try loaded().main
            return try blocking { try await model.embed(texts: texts) }
        }
        truncated.texts += embeddings.count
        for embedding in embeddings {
            if case .truncated(let tokens, _) = embedding.status {
                truncated.count += 1
                truncated.longest = max(truncated.longest, tokens)
            }
        }
        return embeddings.map(\.vector)
    }

    /// One picture's vector. `photo` picks the 140-token image encoder; otherwise the 280-token one. Core AI resizes
    /// the picture to fill its encoder's budget, so a picture already sized for it (`QueryPicture`) passes unchanged.
    func embed(image: CGImage, photo: Bool) throws -> [Float] {
        try withRecovery {
            let (main, photos) = try loaded()
            let model = photo ? photos : main
            return try blocking { try await model.embed(images: [image]) }[0].vector
        }
    }

    /// Frees both models. Safe to call twice.
    func close() {
        main = nil
        photos = nil
    }

    // MARK: Preparing

    /// Where prepared models go: the app group's cache when this process's Info.plist names one (`LookoutAppGroup`)
    /// and its signature carries that group, otherwise Core AI's default cache for this process.
    static let cache: AIModelCache = {
        if let group = Bundle.main.object(forInfoDictionaryKey: "LookoutAppGroup") as? String, !group.isEmpty,
           let shared = AIModelCache(appGroup: group) {
            return shared
        }
        return .default
    }()

    /// Deletes Core AI's prepared models in `cache` (every specialization) for each `.aimodel` the bundles name, so
    /// the next load prepares them again. An entry a loaded model still holds can't be deleted; it's skipped.
    static func forgetPrepared(_ models: CoreAIModels) {
        for (_, url, _) in components(of: models) {
            try? cache.deleteEntries(for: url)
        }
    }

    /// Prepares every model of the bundles for this Mac without loading them for use, with the options
    /// `CoreAIEmbeddings` loads them with (the component's first compute unit; on the GPU, frequent reshapes), so a
    /// later load finds them in the same cache. Run once after the download and after an OS update, in a process that
    /// exits afterwards: preparing raises the process's memory until it does.
    ///
    /// - Parameter each: Hears each model's name, compute unit, seconds, and whether it was already prepared.
    /// - Throws: Core AI's errors for a model that can't be prepared.
    static func prepare(_ models: CoreAIModels,
                        each: (_ name: String, _ unit: String, _ seconds: Double, _ wasCached: Bool) -> Void) throws {
        for (name, url, unit) in components(of: models) {
            let options = {
                var options = SpecializationOptions(preferredComputeUnitKind: unit == "gpu" ? .gpu : .neuralEngine)
                if unit == "gpu" { options.expectFrequentReshapes = true }
                return options
            }()
            let cached = (try? cache.model(for: url, options: options)) != nil
            let started = Date()
            try blocking(priority: .utility) {
                _ = try await AIModel.specialize(contentsOf: url, options: options, cache: cache)
            }
            each(name, unit, Date().timeIntervalSince(started), cached)
        }
    }

    // MARK: Helpers

    private func load() throws {
        let (bundle, photoBundle, priority, cache) = (models.bundle, models.photos, priority, Self.cache)
        let main = try Self.blocking(priority: priority) {
            QueuedEmbeddingModel(try await CoreAIEmbeddingModel(resourcesAt: bundle, cache: cache))
        }
        _ = try Self.blocking(priority: priority) { try await main.embed(texts: ["task: search result | query: warm up"]) }
        let photos = try Self.blocking(priority: priority) {
            QueuedEmbeddingModel(try await CoreAIEmbeddingModel(resourcesAt: photoBundle, cache: cache))
        }
        (self.main, self.photos) = (main, photos)
    }

    private func loaded() throws -> (main: QueuedEmbeddingModel, photos: QueuedEmbeddingModel) {
        guard let main, let photos else { throw WorkerError.failed("the Core AI model is closed") }
        return (main, photos)
    }

    /// Runs `work`; when it fails on the Neural Engine for the first time, prepares the models again (see the type's
    /// note) and runs it once more.
    private func withRecovery<T>(_ work: () throws -> T) throws -> T {
        do {
            return try work()
        } catch where !recovered && "\(error)".contains("neural_engine") {
            recovered = true
            close()
            Self.forgetPrepared(models)
            try load()
            return try work()
        }
    }

    private func blocking<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) throws -> T {
        try Self.blocking(priority: priority, work)
    }

    /// Runs `work` in a detached task and blocks this thread until it's done. Never call it from a Swift concurrency
    /// task: the blocked thread would be one of the pool's.
    static func blocking<T: Sendable>(priority: TaskPriority,
                                      _ work: @escaping @Sendable () async throws -> T) throws -> T {
        let box = ResultBox<T>()
        let done = DispatchSemaphore(value: 0)
        Task.detached(priority: priority) {
            do { box.result = .success(try await work()) } catch { box.result = .failure(error) }
            done.signal()
        }
        done.wait()
        return try box.result!.get()
    }

    /// Each component's name, `.aimodel` and first compute unit, from both bundles' `metadata.json`, every file once
    /// (the photo bundle names the main bundle's text models).
    private static func components(of models: CoreAIModels) -> [(String, URL, String)] {
        var seen = Set<String>()
        var found: [(String, URL, String)] = []
        for bundle in [models.bundle, models.photos] {
            guard let data = try? Data(contentsOf: bundle.appendingPathComponent("metadata.json")),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let assets = root["assets"] as? [String: String],
                  let embedding = root["embedding"] as? [String: Any],
                  let components = embedding["components"] as? [String: [String: Any]]
            else { continue }
            for (name, component) in components.sorted(by: { $0.key < $1.key }) {
                guard let asset = component["asset"] as? String, let path = assets[asset],
                      let unit = (component["compute_units"] as? [String])?.first else { continue }
                let url = bundle.appendingPathComponent(path).standardizedFileURL
                if seen.insert(url.path).inserted {
                    found.append(("\(bundle.lastPathComponent)/\(name)", url, unit))
                }
            }
        }
        return found
    }

    /// The result `blocking` hands from the task to the waiting thread; the semaphore orders the write and the read.
    private final class ResultBox<T>: @unchecked Sendable {
        var result: Result<T, Error>?
    }
}
