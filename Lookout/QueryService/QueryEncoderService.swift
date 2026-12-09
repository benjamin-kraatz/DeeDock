import Foundation

/// The object every XPC connection to `LookoutQueryService` exports: EmbeddingGemma 2's text model, loaded on the
/// first call and kept until the process ends, and its image encoder, loaded only for the first picture.
///
/// It runs on Core AI's Neural Engine when the models folder holds a Core AI bundle (`CoreAIModels`, `CoreAIEmbedder`,
/// whose towers each load on first use), and on llama.cpp otherwise (`LlamaEmbedder`, which attaches its image encoder
/// with `attachMedia`). Core AI's first load ever, and its first after an OS update, prepares the models for the
/// Neural Engine: about 95 s for text and 20–40 s for each image encoder; later loads take about a second.
///
/// Neither embedder takes two calls at once, and NSXPC delivers messages on its own queues, so every call is moved
/// onto one serial queue that alone touches `embedder`. The queue runs at user-initiated QoS: DigUp measured App Nap
/// and efficiency cores stretching a query from 125 to 650 ms at lower priority. A failed load isn't kept, so a call
/// after the model has been downloaded loads it.
///
/// The process exits 120 s after its last call (`IdleExit`), which returns the model's memory: on llama.cpp 215 MB, or
/// about 900 MB with the image encoder; on Core AI about 270 MB, or about 420 MB with both image encoders. The next
/// query relaunches it with the text model only and pays the cold start again (0.3–0.5 s on llama.cpp, about 1 s on
/// Core AI). Loading the encoder into a running service takes another 0.2–0.6 s.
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
        if let llama = embedder as? LlamaEmbedder {
            return try llama.embedImage(pixels: [UInt8](pixels), width: width, height: height)
        }
        let budgets = IndexOptions()
        let tokens = (width / 48) * (height / 48)
        let budget = tokens <= budgets.photoBudget ? budgets.photoBudget : budgets.screenshotBudget
        let picture = QueryPicture(pixels: pixels, width: width, height: height, budget: budget)
        let embedding = try embedder.embedPictures([picture])[0]
        guard let vector = embedding.vector else { throw WorkerError.failed(embedding.error ?? "no vector") }
        return vector
    }

    /// The model with its image encoder, loading either first if needed. Core AI loads its image encoders on their
    /// first picture. Call only on `queue`.
    ///
    /// - Throws: `WorkerError.notFound` while llama.cpp's media file isn't downloaded.
    private func pictureEmbedder() throws -> any Embedder {
        let embedder = try loadedEmbedder()
        guard let llama = embedder as? LlamaEmbedder, !llama.hasMedia else { return embedder }
        guard let media = try LlamaModels.locate(in: QueryModelLocation.folder()).media else {
            throw WorkerError.notFound("\(ModelFiles.media.name) (pictures) isn't downloaded yet")
        }
        try llama.attachMedia(media)
        return llama
    }

    /// The model, loading it (with its warm-up) first if needed: Core AI when there's a bundle
    /// (`QueryModelLocation.coreAIModels`), llama.cpp otherwise, whose warnings go to `Logs/query-service.log`. Call
    /// only on `queue`.
    private func loadedEmbedder() throws -> any Embedder {
        dispatchPrecondition(condition: .onQueue(queue))
        if let embedder { return embedder }
        let loaded: any Embedder
        if let coreAI = QueryModelLocation.coreAIModels() {
            loaded = try CoreAIEmbedder(models: coreAI, priority: .userInitiated)
        } else {
            let models = try LlamaModels.locate(in: QueryModelLocation.folder())
            let log = try? LookoutPaths.standard.logFile("query-service.log")
            loaded = try LlamaEmbedder(models: models, textOnly: true, log: log)
        }
        embedder = loaded
        return loaded
    }
}
