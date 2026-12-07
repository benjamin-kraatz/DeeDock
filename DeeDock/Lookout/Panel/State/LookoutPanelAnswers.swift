import AppKit
import Observation
import OSLog
import SwiftUI

/// The Lookout panel's answer card (DEE-174): when the typed words read as a question, Apple's on-device model reads
/// the top strong results and answers in a sentence or two, citing them. Only answers the app can check against
/// those results show (`LookoutAnswerCheck`); everything else is a quiet line, and results never wait for an answer.
///
/// Timing: an answer starts once the question and its strong results have been still for `pause` (350 ms, as in the
/// mockup). Results that publish during the pause start it again, so the model reads the results the list shows;
/// once the model reads, later results don't restart it.
///
/// Ownership and cancellation: one `task` at a time, tagged with `generation`. Any change of the words, the chip or
/// the scope (`LookoutPanelModel.queryDidChange`) and the panel closing bump the generation and cancel the task,
/// which ends generation in the model; a run that finds its generation stale changes nothing.
///
/// Clips that go away: an answer must never stay actionable on a clip the person deleted, or one that expired or was
/// wiped. `watchedClips` holds the clips a run may read (from the moment it starts), then those the shown answer
/// cites; when one goes (`clipRemoved`, `clipsDidChange`) the run or the answer is dropped and the card goes back to
/// idle. The question stays, so the next results change answers again after the usual pause.
///
/// Main actor, owned by `LookoutPanelModel`.
@MainActor @Observable
final class LookoutPanelAnswers {
    /// The typing pause before an answer starts.
    nonisolated static let pause: Duration = .milliseconds(350)
    /// The longest the model may take, from reading to the last word; later it's "No answer".
    nonisolated static let timeout: Duration = .seconds(6)

    /// What the card shows.
    var phase: LookoutPanelAnswerPhase = .idle
    /// The question's language: the answer's, and the card's words.
    var language: LookoutAnswerLanguage = .english

    @ObservationIgnored private weak var model: LookoutPanelModel?
    @ObservationIgnored private let answerer: any LookoutAnswering
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var stage: Stage = .none
    /// The question being waited on or answered.
    @ObservationIgnored private var question: String?
    /// "Answers need Apple Intelligence" was shown in this panel session.
    @ObservationIgnored private var toldUnavailable = false
    /// The clips the running answer may read, then the ones the shown answer cites; empty otherwise.
    @ObservationIgnored private var watchedClips: Set<ClipID> = []

    /// Where the current question stands, apart from what the card shows.
    private enum Stage {
        /// No question.
        case none
        /// Waiting for the pause; results that publish restart it.
        case waiting
        /// The strong results had no text to read; results that publish try again.
        case noSources
        /// Reading or answered; results that publish change nothing.
        case running
    }

    init(answerer: any LookoutAnswering) {
        self.answerer = answerer
    }

    /// Starts listening to `model`: its question changes and ⌥↩.
    func attach(to model: LookoutPanelModel) {
        self.model = model
        model.queryDidChange = { [weak self] in self?.questionDidChange() }
        model.pasteAnswer = { [weak self] in self?.paste() ?? false }
    }

    // MARK: Events

    /// The words, the chip or the scope changed: what was showing goes, and a question waits for the pause.
    func questionDidChange() {
        cancel()
        guard let model, let question = model.answerQuery, LookoutQuestionDetector.isQuestion(question) else { return }
        self.question = question
        language = LookoutQuestionDetector.language(of: question, fallback: .preferred)
        schedule(question)
    }

    /// The strong results changed: a question still waiting starts its pause again.
    func resultsDidChange() {
        guard stage == .waiting || stage == .noSources, let question else { return }
        task?.cancel()
        generation += 1
        schedule(question)
    }

    /// A clip was deleted from the panel: a run that may read it, or an answer that cites it, is dropped at once.
    func clipRemoved(_ id: ClipID) {
        if watchedClips.contains(id) { drop() }
    }

    /// Clips changed (a delete, an expiry, a wipe, or anything else that bumps `LookoutClipboard.revision`): checks
    /// whether the watched clips are still kept, and drops the run or answer if one isn't. The check is a short,
    /// unowned read; a result that arrives after the generation moved on changes nothing.
    func clipsDidChange() {
        let watched = watchedClips
        guard !watched.isEmpty, let clipboard = model?.clipboard else { return }
        let generation = generation
        Task { [weak self] in
            let gone = await watched.subtracting(clipboard.liveClipIDs(among: watched))
            guard let self, self.generation == generation, !gone.isDisjoint(with: watchedClips) else { return }
            drop()
        }
    }

    /// The panel closed: the run stops and the next session may say once more that answers need Apple Intelligence.
    func panelDidClose() {
        cancel()
        toldUnavailable = false
    }

    // MARK: Actions

    /// Copy on the card: the bold value, or the whole answer. Only an answer that passed the final check
    /// (`.answered`) can be copied or pasted; streamed words (`.streaming`) can't, and the card shows these actions
    /// only then.
    func copy() {
        guard let answer = phase.answer, let model else { return }
        if model.copyText(answer.text.value) != nil {
            model.showToast(String(localized: .lookoutPanelToastAnswerCopied))
            Analytics.track(.lookoutPanelAction(.copyAnswer, section: nil, rank: nil))
        } else {
            model.showToast(String(localized: .lookoutPanelToastCopyFailed))
        }
    }

    /// "Paste in …" and ⌥↩: pastes the bold value, or the whole answer, in the app in front. False when no answer
    /// shows (⌥↩ beeps).
    @discardableResult
    func paste() -> Bool {
        guard let answer = phase.answer, let model else { return false }
        Analytics.track(.lookoutPanelAction(.pasteAnswer, section: nil, rank: nil))
        model.pasteText(answer.text.value)
        return true
    }

    // MARK: Running

    private func cancel() {
        generation += 1
        task?.cancel()
        task = nil
        stage = .none
        question = nil
        watchedClips = []
        phase = .idle
    }

    /// A clip the run reads or the answer cites went away: back to idle, keeping the question, so the next results
    /// change (the list dropping that clip, usually) starts a new answer after the pause.
    private func drop() {
        generation += 1
        task?.cancel()
        task = nil
        watchedClips = []
        stage = question == nil ? .none : .waiting
        phase = .idle
    }

    private func schedule(_ question: String) {
        stage = .waiting
        let generation = generation
        task = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            guard !Task.isCancelled, let self, self.generation == generation else { return }
            await run(question, generation: generation)
        }
    }

    private func run(_ question: String, generation: Int) async {
        guard let model else { return }
        guard answerer.isAvailable else {
            stage = .running
            if !toldUnavailable {
                toldUnavailable = true
                phase = .unavailable
                Analytics.track(.lookoutAnswerShown(outcome: .unavailable, sourceCount: 0))
            }
            return
        }
        // Every clip that may be read is watched from now on, so one deleted while the sources are read drops the run.
        watchedClips = Set(model.content.sections.flatMap(\.strong).compactMap { $0.clip?.id })
        let sources = await model.answerSources(limit: LookoutAnswerPrompt.sourceLimit)
        guard !Task.isCancelled, self.generation == generation else { return }
        guard !sources.isEmpty else {
            watchedClips = []
            stage = .noSources
            return
        }
        stage = .running
        let prompt = LookoutAnswerPrompt(question: question, language: language,
                                         sources: sources.map {
                                             .init(label: Self.label(for: $0), text: $0.text, focus: $0.focus)
                                         })
        // The budget may leave the last results out; only the ones read can be cited.
        let read = Array(sources.prefix(prompt.excerpts.count))
        watchedClips = Self.clipIDs(read)
        phase = .reading(sourceCount: read.count)

        let streams = !model.reduceMotion
        let progress = RunProgress()
        let started = ContinuousClock.now
        let characters = prompt.excerpts.reduce(0) { $0 + $1.count }
        let log = { (outcome: String) in
            let seconds = (ContinuousClock.now - started).formatted(.units(allowed: [.seconds, .milliseconds]))
            LookoutPanelPerf.logger.notice("""
                Lookout answer: \(outcome, privacy: .public); read \(read.count) sources, \
                \(characters) characters; \(seconds, privacy: .public)
                """)
        }
        let result = await answerer.answer(prompt, timeout: Self.timeout) { [weak self] draft in
            guard let self, self.generation == generation else { return false }
            if draft.answerable == false {
                progress.stop = .noAnswer
                return false
            }
            // Fields arrive in order, so once the answer starts the sources and the quote are complete: the quote is
            // checked before any answer text shows.
            guard let answer = draft.answer else { return true }
            if !progress.quoteChecked {
                progress.quoteChecked = true
                let cited = LookoutAnswerCheck.validSources(draft.sources ?? [], count: prompt.excerpts.count)
                guard LookoutAnswerCheck.quoteSource(draft.quote ?? "", cited: cited, sources: prompt.excerpts) != nil
                else {
                    progress.stop = .failedCheck
                    progress.reason = LookoutAnswerCheck.failureReason(draft, sources: prompt.excerpts)
                    return false
                }
            }
            if streams { phase = .streaming(LookoutAnswerText(markdown: answer)) }
            return true
        }
        guard !Task.isCancelled, self.generation == generation else { return }

        switch result {
        case .finished(let draft):
            switch LookoutAnswerCheck.verify(draft, sources: prompt.excerpts) {
            case .answered(let checked):
                let answer = LookoutPanelAnswer(text: checked.text, sources: checked.sources.map { read[$0 - 1] },
                                                quoteSource: checked.quoteSource + 1)
                watchedClips = Self.clipIDs(answer.sources)
                log("answered from sources \(checked.sources)")
                phase = .answered(answer)
                announce(answer)
                Analytics.track(.lookoutAnswerShown(outcome: .answered, sourceCount: read.count))
            case .noAnswer:
                log(draft.answerable == true ? "the model wrote no answer" : "the model said the sources don't hold it")
                finish(.noAnswer, sourceCount: read.count)
            case .failedCheck:
                log("failed the check: " + LookoutAnswerCheck.failureReason(draft, sources: prompt.excerpts))
                finish(.failedCheck, sourceCount: read.count)
            }
        case .stopped:
            log(progress.stop == .failedCheck ? "failed the check while streaming: \(progress.reason ?? "")"
                : "the model said the sources don't hold it")
            finish(progress.stop ?? .noAnswer, sourceCount: read.count)
        case .timedOut:
            log("timed out")
            finish(.timedOut, sourceCount: read.count)
        case .failed:
            log("the model failed")
            finish(.noAnswer, sourceCount: read.count)
        case .cancelled:
            break
        }
    }

    /// No card: the quiet "No answer" line.
    private func finish(_ outcome: AnalyticsLookoutAnswerOutcome, sourceCount: Int) {
        watchedClips = []
        phase = .noAnswer
        Analytics.track(.lookoutAnswerShown(outcome: outcome, sourceCount: sourceCount))
    }

    /// VoiceOver reads the answer as it appears, in the card's language.
    private func announce(_ answer: LookoutPanelAnswer) {
        var resource = LocalizedStringResource.lookoutAnswerAnnouncement(answer.text.plain)
        resource.locale = language.locale
        AccessibilityNotification.Announcement(String(localized: resource)).post()
    }

    /// The clips among `sources`.
    private static func clipIDs(_ sources: [LookoutPanelAnswerSource]) -> Set<ClipID> {
        Set(sources.compactMap { if case .clip(let id) = $0.id { id } else { nil } })
    }

    /// What the model is told a source is. English, like the instructions; app and file names as macOS gives them.
    private static func label(for source: LookoutPanelAnswerSource) -> String {
        switch source.kind {
        case .clip(let kind):
            let what = kind == .picture ? "Text read in a picture copied" : "Clipboard copy"
            return source.appName.map { "\(what) from \($0)" } ?? what
        case .file:
            return "File \"\(source.title)\""
        }
    }
}

/// What a run's progress callback learned, read once the run ends.
@MainActor
private final class RunProgress {
    var quoteChecked = false
    var stop: AnalyticsLookoutAnswerOutcome?
    /// Why the check stopped the run, for the log.
    var reason: String?
}
