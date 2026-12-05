import Foundation
import os

/// Finishes clips after they're kept: reads the text in copied pictures (OCR), then embeds clips through Lookout's
/// query encoder so meaning search finds them. Capture never waits for it: a clip is searchable by words the moment
/// it's stored, and by meaning once this has run.
///
/// Work runs `ClipboardLimits.processingDelay` after the last `schedule()`, so a burst of copies is one batch and the
/// query service launches once for it. Pictures are read before they're embedded, because the text in them decides
/// whether they're sized as screenshots. Text is embedded in small batches, pictures one at a time.
///
/// Without the model (Lookout not set up, or its download unfinished) clips wait with `ClipVectorState.waiting`, and
/// words find them meanwhile. When the encoder fails, embedding waits `ClipboardLimits.embeddingRetryDelay` before
/// trying again; `modelDidArrive()` ends the wait at once.
///
/// Main actor, which only orders the steps: decoding and OCR run on a dispatch queue (`ClipPictureReading`), the
/// encoder in its own process, SQLite in `ClipStore`. One task at a time, `task`, at utility priority; `stop()`
/// cancels it and the retry, and every step checks for cancellation, so nothing runs once Clipboard is off.
@MainActor
final class ClipProcessor {
    /// How many clips one step takes.
    nonisolated static let batchSize = 8

    private let store: ClipStore
    private let encoder: () -> (any LookoutQueryEncoding)?
    private let modelsFolder: URL
    private var task: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    /// True while `task` is past its delay and working; another `schedule()` then asks for one more pass.
    private var isWorking = false {
        didSet { if isWorking != oldValue { onWorkingChanged?(isWorking) } }
    }
    private var needsAnotherPass = false
    /// The encoder failed: embedding waits for `retryTask` or `modelDidArrive()`.
    private var embeddingBlocked = false
    /// Called after a step changed clips (text read, vectors stored), so lists and searches can refresh.
    var onChange: (() -> Void)?
    /// Called when work starts (true) and when it ends or stops (false), for the panel's "Adding a clip…".
    var onWorkingChanged: ((Bool) -> Void)?

    /// - Parameters:
    ///   - encoder: The query encoder, or nil when there's none (previews, tests without one).
    ///   - modelsFolder: Where Lookout keeps the model files (`LookoutPaths.models`): which of them are there decides
    ///     what can be embedded.
    init(store: ClipStore, encoder: @escaping () -> (any LookoutQueryEncoding)?, modelsFolder: URL) {
        self.store = store
        self.encoder = encoder
        self.modelsFolder = modelsFolder
    }

    /// Processes waiting clips `delay` from now, replacing an earlier schedule that hasn't started.
    func schedule(after delay: Duration = ClipboardLimits.processingDelay) {
        if isWorking {
            needsAnotherPass = true
            return
        }
        task?.cancel()
        task = Task(priority: .utility) { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.run()
        }
    }

    /// The model files arrived: embedding stops waiting and runs now.
    func modelDidArrive() {
        retryTask?.cancel()
        retryTask = nil
        embeddingBlocked = false
        schedule(after: .zero)
    }

    /// Cancels everything. A later `schedule()` starts afresh.
    func stop() {
        task?.cancel()
        task = nil
        retryTask?.cancel()
        retryTask = nil
        isWorking = false
        needsAnotherPass = false
        embeddingBlocked = false
    }

    private func run() async {
        isWorking = true
        repeat {
            needsAnotherPass = false
            await readPictures()
            await embedWaiting()
        } while needsAnotherPass && !Task.isCancelled
        // `stop()` may have replaced everything meanwhile; only the current task clears its own state.
        guard !Task.isCancelled else { return }
        isWorking = false
        task = nil
    }

    // MARK: OCR

    private func readPictures() async {
        while !Task.isCancelled {
            guard let jobs = try? await store.pendingOCR(limit: Self.batchSize), !jobs.isEmpty else { return }
            for job in jobs {
                guard !Task.isCancelled else { return }
                let text: String?
                do {
                    text = try await ClipPictureReading.text(at: job.pictureURL)
                } catch is CancellationError {
                    return
                } catch {
                    // An unreadable picture has no text; marking it read keeps it from blocking the queue.
                    text = nil
                }
                guard (try? await store.setOCR(job.id, text: text)) != nil else { return }
                onChange?()
            }
        }
    }

    // MARK: Embedding

    /// The kinds the encoder can embed now: text once the text model is downloaded, pictures once the image encoder
    /// is too (`ModelFiles`).
    private var embeddableKinds: Set<ClipKind> {
        let missing = Set(ModelFiles.missing(in: modelsFolder).map(\.name))
        guard !missing.contains(ModelFiles.text.name) else { return [] }
        return missing.contains(ModelFiles.media.name) ? [.text, .files] : [.text, .files, .picture]
    }

    private func embedWaiting() async {
        guard !embeddingBlocked, let encoder = encoder() else { return }
        let kinds = embeddableKinds
        while !Task.isCancelled {
            guard let jobs = try? await store.pendingEmbeddings(limit: Self.batchSize, kinds: kinds), !jobs.isEmpty
            else { return }
            do {
                try await embed(jobs, with: encoder)
                onChange?()
            } catch is CancellationError {
                return
            } catch {
                LookoutLog.logger.info("Clipboard embedding waits: \(String(describing: error), privacy: .public)")
                blockEmbedding()
                return
            }
        }
    }

    /// Embeds one step's clips: the texts in one call, then each picture.
    ///
    /// - Throws: The encoder's error, `CancellationError`, or `ClipStore.Failure.closed`.
    private func embed(_ jobs: [ClipEmbeddingJob], with encoder: any LookoutQueryEncoding) async throws {
        let texts = jobs.filter { $0.kind != .picture }
        if !texts.isEmpty {
            let vectors = try await encoder.embed(documents: texts.map { Prompts.document(title: nil, text: $0.text) })
            try Task.checkCancellation()
            for (job, vector) in zip(texts, vectors) { try await store.setVector(job.id, vector) }
        }
        for job in jobs where job.kind == .picture {
            try Task.checkCancellation()
            guard let url = job.pictureURL,
                  let picture = try? await ClipPictureReading.queryPicture(at: url, screenshot: job.looksLikeScreenshot)
            else {
                // Unreadable, or too thin for the encoder: words still find it.
                try await store.setNoVector(job.id)
                continue
            }
            let vector = try await encoder.embed(picture: picture)
            try Task.checkCancellation()
            try await store.setVector(job.id, vector)
        }
    }

    private func blockEmbedding() {
        embeddingBlocked = true
        retryTask?.cancel()
        retryTask = Task(priority: .utility) { [weak self] in
            try? await Task.sleep(for: ClipboardLimits.embeddingRetryDelay)
            guard !Task.isCancelled, let self else { return }
            retryTask = nil
            embeddingBlocked = false
            schedule(after: .zero)
        }
    }

    isolated deinit {
        task?.cancel()
        retryTask?.cancel()
    }
}
