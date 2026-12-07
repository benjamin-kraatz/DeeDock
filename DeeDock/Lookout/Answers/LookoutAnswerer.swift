import Foundation
import FoundationModels
import OSLog

/// How an answer run ended.
nonisolated enum LookoutAnswerRun: Equatable, Sendable {
    /// The model finished; the draft still has to pass `LookoutAnswerCheck`.
    case finished(LookoutAnswerDraft)
    /// `progress` asked to stop (the model said it can't answer, or its quote didn't check out).
    case stopped
    /// The time limit passed first.
    case timedOut
    /// The model declined (guardrails, a refusal) or failed. German content sometimes trips the guardrails ("May
    /// contain unsafe content"), so this is a quiet "no answer", never an error.
    case failed
    /// The calling task was cancelled: a newer question took over.
    case cancelled
}

/// Answers a question from numbered sources. `LookoutOnDeviceAnswerer` uses Apple's on-device model; previews and
/// tests need none.
@MainActor
protocol LookoutAnswering {
    /// The model can run now.
    var isAvailable: Bool { get }

    /// Runs `prompt`, calling `progress` with the draft as it grows (fields arrive in `LookoutGeneratedAnswer`'s
    /// order). `progress` returns false to stop generation. Never throws.
    func answer(_ prompt: LookoutAnswerPrompt, timeout: Duration,
                progress: @escaping @MainActor (LookoutAnswerDraft) -> Bool) async -> LookoutAnswerRun
}

/// The answer the model generates. Properties are generated in declaration order, which the panel relies on:
/// `answerable` first (a "no" ends the run early), then the sources and the quote, which the app checks before any
/// answer text shows, and the answer last, streamed into the card.
@Generable(description: "An answer to the question, taken only from the numbered sources.")
nonisolated struct LookoutGeneratedAnswer {
    @Guide(description: "True only when the sources clearly state the answer to the question.")
    var answerable: Bool
    @Guide(description: "The numbers of the sources the answer comes from, most important first. Empty when not answerable.",
           .maximumCount(4))
    var sources: [Int]
    @Guide(description: "A short span copied character for character from the first cited source that contains the answer. Empty when not answerable.")
    var quote: String
    @Guide(description: "One or two short sentences answering only the question. A single key value goes in **double asterisks**; a list of steps or ideas has none. Empty when not answerable.")
    var answer: String
}

private extension LookoutAnswerDraft {
    nonisolated init(_ partial: LookoutGeneratedAnswer.PartiallyGenerated) {
        self.init(answerable: partial.answerable, sources: partial.sources, quote: partial.quote,
                  answer: partial.answer)
    }
}

/// Answers with Apple Intelligence on this Mac, the way `FlixLanguageModel` runs it: a fresh session per question,
/// greedy sampling, a hard time limit, silent failure. Never Robi's Claude path: clips and files stay on the Mac.
///
/// AI observability gets metadata only (`includesContent: false`, span `lookout_answer`): latency, the token limit
/// and a closed error code, never the question, a source or the answer.
///
/// Main actor: the session is created and awaited here; the model runs out of process.
@MainActor
struct LookoutOnDeviceAnswerer: LookoutAnswering {
    var isAvailable: Bool { FlixLanguageModel.isAvailable }

    func answer(_ prompt: LookoutAnswerPrompt, timeout: Duration,
                progress: @escaping @MainActor (LookoutAnswerDraft) -> Bool) async -> LookoutAnswerRun {
        guard isAvailable, !Task.isCancelled else { return .failed }
        let limit = LookoutAnswerPrompt.maximumResponseTokens
        let started = Date()
        let work = Task { () throws -> LookoutAnswerDraft? in
            let session = LanguageModelSession(model: SystemLanguageModel.default, instructions: prompt.instructions)
            let stream = session.streamResponse(to: prompt.prompt, generating: LookoutGeneratedAnswer.self,
                                                options: GenerationOptions(samplingMode: .greedy,
                                                                           maximumResponseTokens: limit))
            var draft = LookoutAnswerDraft()
            for try await snapshot in stream {
                try Task.checkCancellation()
                draft = LookoutAnswerDraft(snapshot.content)
                // Leaving the loop drops the stream, which ends generation.
                guard progress(draft) else { return nil }
            }
            return draft
        }
        // The deadline cancels the work, which ends generation; `expired` tells a timeout from a newer question.
        let deadline = Deadline()
        let timer = Task {
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            deadline.expired = true
            work.cancel()
        }
        defer { timer.cancel() }
        let result = await withTaskCancellationHandler {
            await work.result
        } onCancel: {
            work.cancel()
        }
        let run: LookoutAnswerRun
        var failure: Error?
        switch result {
        case .success(let draft?): run = .finished(draft)
        case .success(nil): run = .stopped
        case .failure(let error):
            if Task.isCancelled {
                run = .cancelled
            } else if deadline.expired {
                run = .timedOut
            } else {
                run = .failed
                if !(error is CancellationError) { failure = error }
            }
        }
        Self.observe(started: started, limit: limit, error: failure, timedOut: run == .timedOut)
        return run
    }

    /// Reports the call without content, detached so a cancelled run still reports.
    private static func observe(started: Date, limit: Int, error: Error?, timedOut: Bool) {
        let code: AIObservability.ErrorCode? = timedOut ? .timeout : error.map { AIObservability.ErrorCode($0) }
        if let code, !timedOut {
            // The run's own outcome line ("Lookout answer: the model failed") comes from the panel; this adds why.
            LookoutPanelPerf.logger.notice("Lookout model error: \(code.rawValue, privacy: .public)")
        }
        Task.detached {
            await AIObservability.capture(trace: AIObservability.makeTrace(), name: "lookout_answer", input: "",
                                          startedAt: started, maximumResponseTokens: limit, stream: true,
                                          errorCode: code, includesContent: false)
        }
    }
}

/// Whether a run's time limit passed. Main actor, like the run that reads it.
@MainActor
private final class Deadline {
    var expired = false
}
