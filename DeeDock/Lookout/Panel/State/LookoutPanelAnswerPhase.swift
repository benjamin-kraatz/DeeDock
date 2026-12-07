import Foundation

/// A checked answer as the card shows it: the text and the results it cites, numbered 1… in the card.
nonisolated struct LookoutPanelAnswer: Equatable, Sendable {
    let text: LookoutAnswerText
    /// The cited results in the order the model cited them; the card numbers them from 1.
    let sources: [LookoutPanelAnswerSource]
    /// The card's number (1-based) of the source the quote was found in: "Quote found in source 1".
    let quoteSource: Int
}

/// Where the answer card stands (the mockup's `S.ans.phase`).
nonisolated enum LookoutPanelAnswerPhase: Equatable, Sendable {
    /// No card: no question, or results still settling.
    case idle
    /// The model is reading: the shimmer and "Reading N results…".
    case reading(sourceCount: Int)
    /// The answer is arriving; the quote already checked out.
    case streaming(LookoutAnswerText)
    case answered(LookoutPanelAnswer)
    /// The quiet line "No answer in your clips and files. Results below.": the model found none, the check failed,
    /// the model declined or failed, or the time ran out.
    case noAnswer
    /// The quiet line "Answers need Apple Intelligence. Showing results.", once per panel session.
    case unavailable

    var answer: LookoutPanelAnswer? {
        if case .answered(let answer) = self { answer } else { nil }
    }

    /// A card (not a quiet line) is showing.
    var showsCard: Bool {
        switch self {
        case .reading, .streaming, .answered: true
        case .idle, .noAnswer, .unavailable: false
        }
    }
}
