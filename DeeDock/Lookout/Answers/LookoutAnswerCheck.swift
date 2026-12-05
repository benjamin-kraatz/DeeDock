import Foundation

/// What the model returned for a question, as far as it got. Every field is nil until the model wrote it; the fields
/// arrive in this order (see `LookoutGeneratedAnswer`).
nonisolated struct LookoutAnswerDraft: Equatable, Sendable {
    var answerable: Bool?
    /// 1-based numbers into the sources the model read.
    var sources: [Int]?
    var quote: String?
    var answer: String?
}

/// An answer that passed `LookoutAnswerCheck`: its text, the sources it cites, and where its quote was found.
nonisolated struct LookoutCheckedAnswer: Equatable, Sendable {
    let text: LookoutAnswerText
    /// 1-based numbers into the sources the model read, valid and without repeats, in the order the model cited them.
    let sources: [Int]
    /// The position in `sources` (0-based) of the source the quote was found in.
    let quoteSource: Int
}

/// Checks an answer against the sources it claims before the card shows it (DEE-174). The on-device model is small;
/// an answer is only shown when the app can confirm it came from the person's own clips and files.
///
/// An answer passes when the model said it can answer, cites at least one source it was given, its quote (an exact
/// span the model copied) is found in a cited source, and every **bold** value is backed by a cited source
/// (`valueAppears`). Text is compared after `normalized(_:)`; bold values after `compact(_:)`, so "27,80 €" matches
/// "EUR 27,80". Matching a bold value is a cheap guard against a value the model made up, not proof.
nonisolated enum LookoutAnswerCheck {
    nonisolated enum Verdict: Equatable, Sendable {
        case answered(LookoutCheckedAnswer)
        /// The model said the sources don't hold the answer, or wrote none.
        case noAnswer
        /// The model answered, but its sources, quote or value didn't check out.
        case failedCheck
    }

    /// A quote shorter than this (after normalizing) proves nothing.
    static let minimumQuoteLength = 3

    /// The verdict on a finished `draft` over `sources` (the texts the model read, in order).
    static func verify(_ draft: LookoutAnswerDraft, sources: [String]) -> Verdict {
        guard draft.answerable == true, let markdown = draft.answer else { return .noAnswer }
        let text = LookoutAnswerText(markdown: markdown)
        guard !text.isEmpty else { return .noAnswer }
        let cited = validSources(draft.sources ?? [], count: sources.count)
        guard !cited.isEmpty, let quoteSource = quoteSource(draft.quote ?? "", cited: cited, sources: sources)
        else { return .failedCheck }
        let citedTexts = cited.map { sources[$0 - 1] }
        for value in text.boldValues where !valueAppears(value, in: citedTexts) {
            return .failedCheck
        }
        return .answered(LookoutCheckedAnswer(text: text, sources: cited, quoteSource: quoteSource))
    }

    /// Whether a bold `value` is backed by one of `citedTexts` (the cited sources as the model read them).
    ///
    /// First the whole value, `compact`ed, must appear in one cited text. Failing that, a value with digits passes
    /// when its digit runs appear in one cited text as the same runs, in the same order, one right after the other:
    /// the answer is in the question's language, so "Donnerstag um 14:00" from a source saying "Thursday 14:00" must
    /// pass. Runs scattered over a source don't count, so "14:30" fails against "14:00 on the 30th", and a made-up
    /// number still fails. A value without digits must appear whole.
    static func valueAppears(_ value: String, in citedTexts: [String]) -> Bool {
        let whole = compact(value)
        guard !whole.isEmpty else { return true }
        if citedTexts.contains(where: { compact($0).contains(whole) }) { return true }
        let runs = digitRuns(normalized(value))
        guard !runs.isEmpty else { return false }
        return citedTexts.contains { text in
            let sourceRuns = digitRuns(normalized(text))
            guard sourceRuns.count >= runs.count else { return false }
            return (0...(sourceRuns.count - runs.count)).contains { start in
                Array(sourceRuns[start..<(start + runs.count)]) == runs
            }
        }
    }

    /// The runs of digits in `text`, in order: "14:00 on the 30th" gives ["14", "00", "30"].
    private static func digitRuns(_ text: String) -> [Substring] {
        text.split(whereSeparator: { !$0.isNumber })
    }

    /// The position in `cited` of the first source that contains `quote`, or nil when none does or the quote is too
    /// short. Runs as soon as the model finished the quote, before any answer text shows.
    static func quoteSource(_ quote: String, cited: [Int], sources: [String]) -> Int? {
        let quote = normalized(trimmingQuoteMarks(quote))
        guard quote.count >= minimumQuoteLength else { return nil }
        return cited.firstIndex { number in
            sources.indices.contains(number - 1) && normalized(sources[number - 1]).contains(quote)
        }
    }

    /// `numbers` within 1…`count`, first occurrence kept.
    static func validSources(_ numbers: [Int], count: Int) -> [Int] {
        var seen = Set<Int>()
        return numbers.filter { $0 >= 1 && $0 <= count && seen.insert($0).inserted }
    }

    /// Case, accents and widths folded, typographic quotes and dashes made plain, whitespace collapsed to single
    /// spaces.
    static func normalized(_ text: String) -> String {
        var folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
        for (fancy, plain) in typography {
            folded = folded.replacingOccurrences(of: fancy, with: plain)
        }
        return folded.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// `normalized(_:)` with only letters and digits left: values compare across spacing, punctuation and currency
    /// signs.
    static func compact(_ text: String) -> String {
        String(normalized(text).unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(Character.init))
    }

    /// Quotation marks and ellipses the model may put around a quote.
    private static func trimmingQuoteMarks(_ quote: String) -> String {
        quote.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'“”„‘’‚«»‹›….")))
    }

    private static let typography: [(String, String)] = [
        ("“", "\""), ("”", "\""), ("„", "\""), ("«", "\""), ("»", "\""),
        ("‘", "'"), ("’", "'"), ("‚", "'"),
        ("–", "-"), ("—", "-"), ("‑", "-"), ("\u{00A0}", " "), ("\u{202F}", " "),
    ]
}
