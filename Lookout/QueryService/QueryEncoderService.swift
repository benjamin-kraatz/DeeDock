import Foundation

/// The object every XPC connection to `LookoutQueryService` exports: EmbeddingGemma 2 on Core AI's Neural Engine
/// (`CoreAIEmbedder`), loaded on the first call and kept until the process ends. Its text models load with it; each
/// image encoder loads on its first picture. The first load ever, and the first after an OS update, prepares the
/// models for the Neural Engine: about 95 s for text and 20–40 s for each image encoder (the index service usually
/// did it already, into the cache both share); later loads take about a second.
///
/// The embedder doesn't take two calls at once, and NSXPC delivers messages on its own queues, so every call is moved
/// onto one serial queue that alone touches `embedder`. The queue runs at user-initiated QoS: DigUp measured App Nap
/// and efficiency cores stretching a query from 125 to 650 ms at lower priority. A failed load isn't kept, so a call
/// after the model has been downloaded loads it.
///
/// The process exits 120 s after its last call (`IdleExit`), which returns the model's memory: about 270 MB, or about
/// 420 MB with both image encoders. The next query relaunches it and pays the cold start again (about 1 s).
final class QueryEncoderService: NSObject, LookoutQueryServing, @unchecked Sendable {
    /// Shared by all connections, so they share one loaded model.
    static let shared = QueryEncoderService()

    /// Seconds without a call before the service exits.
    static let idleSeconds = 120

    private let queue: DispatchQueue
    /// Only read or written on `queue`.
    private var embedder: (any Embedder)?
    /// Exiting frees the model with the rest of the process, so there's nothing to clean up first.
    private let idleExit: IdleExit

    override init() {
        let queue = DispatchQueue(label: "Lookout.QueryEncoder", qos: .userInitiated)
        self.queue = queue
        idleExit = IdleExit(after: Self.idleSeconds, on: queue)
        super.init()
    }

    /// Starts the idle countdown for a launch that never gets a call.
    func startIdleCountdown() {
        idleExit.arm()
    }

    func embedQueries(_ texts: [String], reply: @escaping @Sendable (Data?, String?) -> Void) {
        idleExit.disarm()
        queue.async {
            defer { self.idleExit.arm() }
            do {
                let vectors = try self.loadedEmbedder().embedTexts(texts)
                reply(QueryVectorRows.encode(vectors), nil)
            } catch {
                reply(nil, "\(error)")
            }
        }
    }

    func warmUp(reply: @escaping @Sendable (String?) -> Void) {
        idleExit.disarm()
        queue.async {
            defer { self.idleExit.arm() }
            do {
                _ = try self.loadedEmbedder()
                reply(nil)
            } catch {
                reply("\(error)")
            }
        }
    }

    func embedPicture(_ pixels: Data, width: Int, height: Int, reply: @escaping @Sendable (Data?, String?) -> Void) {
        idleExit.disarm()
        queue.async {
            defer { self.idleExit.arm() }
            do {
                let vector = try self.embedPicture(pixels, width: width, height: height)
                reply(QueryVectorRows.encode([vector]), nil)
            } catch {
                reply(nil, "\(error)")
            }
        }
    }

    func warmUpPictureReader(reply: @escaping @Sendable (String?) -> Void) {
        idleExit.disarm()
        queue.async {
            defer { self.idleExit.arm() }
            do {
                _ = try self.pictureEmbedder()
                reply(nil)
            } catch {
                reply("\(error)")
            }
        }
    }

    /// One picture's vector. The app sized it as a screenshot or a photo (`QueryPicture`) and sends only its pixels;
    /// a picture of at most 140 soft tokens (48 × 48 px each) was sized as a photo, and Core AI takes it with its
    /// photo encoder. Call only on `queue`.
    private func embedPicture(_ pixels: Data, width: Int, height: Int) throws -> [Float] {
        let embedder = try pictureEmbedder()
        let budgets = IndexOptions()
        let tokens = (width / 48) * (height / 48)
        let budget = tokens <= budgets.photoBudget ? budgets.photoBudget : budgets.screenshotBudget
        let picture = QueryPicture(pixels: pixels, width: width, height: height, budget: budget)
        let embedding = try embedder.embedPictures([picture])[0]
        guard let vector = embedding.vector else { throw WorkerError.failed(embedding.error ?? "no vector") }
        return vector
    }

    /// The model, for a picture. Core AI loads each image encoder on its first picture, so this is the loaded model.
    /// Call only on `queue`.
    private func pictureEmbedder() throws -> any Embedder {
        try loadedEmbedder()
    }

    /// The model, loading it (with its warm-up) first if needed (`QueryModelLocation.models`). Call only on `queue`.
    ///
    /// - Throws: `WorkerError.notFound` while the bundle isn't downloaded, or Core AI's errors.
    private func loadedEmbedder() throws -> any Embedder {
        dispatchPrecondition(condition: .onQueue(queue))
        if let embedder { return embedder }
        guard let models = QueryModelLocation.models() else {
            throw WorkerError.notFound("no \(ModelFiles.folderName) in \(ModelFiles.installed.path) yet")
        }
        let loaded = try CoreAIEmbedder(models: models, priority: .userInitiated)
        embedder = loaded
        return loaded
    }
}
