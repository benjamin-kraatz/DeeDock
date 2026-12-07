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
/// An answer passes when the model said it can answer, cites at least one source it was given, its quote (a span the
/// model copied, `quoteSource`) is found in a cited source, and every **bold** value is backed by a cited source
/// (`valueAppears`). Text is compared after `normalized(_:)`; bold values token by token (`tokens(_:)`), so "27,80 €"
/// matches "EUR 27,80" but "€27.80" doesn't match "€127.80". Matching a bold value is a cheap guard against a value
/// the model made up, not proof.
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

    /// Why `verify` found `draft` failing, in a few words for the log. Never the draft's or a source's text.
    static func failureReason(_ draft: LookoutAnswerDraft, sources: [String]) -> String {
        let cited = validSources(draft.sources ?? [], count: sources.count)
        if cited.isEmpty { return "cites no source it read" }
        if quoteSource(draft.quote ?? "", cited: cited, sources: sources) == nil {
            let quote = draft.quote ?? ""
            guard !quote.isEmpty else { return "no quote" }
            // How close the quote came, in counts only: a near miss and a paraphrase need different fixes.
            let quoteTokens = tokens(normalized(trimmingQuoteMarks(quote)))
            let best = cited.map { quoteMatch(quoteTokens, in: tokens(normalized(sources[$0 - 1]))) }
                .max { $0.covered < $1.covered } ?? (0, 0)
            return "quote not in cited sources \(cited) (\(quoteTokens.count) words, \(best.covered) found in order, "
                + "longest run \(best.longest))"
        }
        return "bold value not in cited sources \(cited)"
    }

    /// Whether a bold `value` is backed by one of `citedTexts` (the cited sources as the model read them).
    ///
    /// Matching is token-bounded, never a substring test: "€27.80" must not pass against "€127.80". Both sides are
    /// `normalized` and cut into `tokens` (runs of letters and runs of digits, everything else separating them), and
    /// the value's tokens must follow each other, in order, somewhere in one cited text, so "27,80 €" matches "TOTAL
    /// EUR 27,80".
    ///
    /// Failing that, a value with digits passes when its digit runs alone do so in one cited text: the answer is in
    /// the question's language, so "Donnerstag um 14:00" from a source saying "Thursday 14:00" must pass. Runs
    /// scattered over a source don't count, so "14:30" fails against "14:00 on the 30th". A value without digits must
    /// match on its words.
    static func valueAppears(_ value: String, in citedTexts: [String]) -> Bool {
        let valueTokens = tokens(normalized(value))
        guard !valueTokens.isEmpty else { return true }
        let sourceTokens = citedTexts.map { tokens(normalized($0)) }
        if sourceTokens.contains(where: { containsRun(valueTokens, in: $0) }) { return true }
        let digits = valueTokens.filter(isDigitRun)
        guard !digits.isEmpty else { return false }
        return sourceTokens.contains { containsRun(digits, in: $0.filter(isDigitRun)) }
    }

    /// `text` cut into runs of letters and runs of digits, in order; anything else (spaces, punctuation, currency
    /// signs) only separates them, and a letter next to a digit starts a new run. "€127.80" gives ["127", "80"],
    /// "14:00 on the 30th" gives ["14", "00", "on", "the", "30", "th"].
    static func tokens(_ text: String) -> [Substring] {
        var result: [Substring] = []
        var start: String.Index?
        var startIsDigit = false
        for index in text.indices {
            let character = text[index]
            let isDigit = character.isNumber
            let isPart = isDigit || character.isLetter
            if let current = start, !isPart || isDigit != startIsDigit {
                result.append(text[current..<index])
                start = nil
            }
            if isPart, start == nil {
                start = index
                startIsDigit = isDigit
            }
        }
        if let start { result.append(text[start...]) }
        return result
    }

    private static func isDigitRun(_ token: Substring) -> Bool {
        token.first?.isNumber == true
    }

    /// Whether `run` appears in `tokens` as a contiguous sub-sequence.
    private static func containsRun(_ run: [Substring], in tokens: [Substring]) -> Bool {
        guard !run.isEmpty, tokens.count >= run.count else { return false }
        return (0...(tokens.count - run.count)).contains { start in
            tokens[start..<(start + run.count)].elementsEqual(run)
        }
    }

    /// The position in `cited` of the first source that contains `quote`, or nil when none does or the quote is too
    /// short. Runs as soon as the model finished the quote, before any answer text shows.
    ///
    /// The quote matches when its words and numbers (`tokens`) follow each other in the source, whatever stands
    /// between them: the model drops a Markdown or code file's formatting when it copies a span (`ORG`/`OTH` becomes
    /// ORG/OTH, **Frist** becomes Frist), and that's still the source's text.
    ///
    /// A quote of at least `tolerantQuoteWords` words also matches when nearly all of it is the source's text:
    /// `quoteCoverage` of its words found in order (`quoteMatch`). The model copies a long span but often changes a
    /// word on the way (an ending, a word it fixes or drops), and that's still a span it read, not one it made up.
    static func quoteSource(_ quote: String, cited: [Int], sources: [String]) -> Int? {
        let quote = normalized(trimmingQuoteMarks(quote))
        guard quote.count >= minimumQuoteLength else { return nil }
        let quoteTokens = tokens(quote)
        let needed = Int((Double(quoteTokens.count) * quoteCoverage).rounded(.up))
        return cited.firstIndex { number in
            guard sources.indices.contains(number - 1) else { return false }
            let sourceTokens = tokens(normalized(sources[number - 1]))
            if containsRun(quoteTokens, in: sourceTokens) { return true }
            return quoteTokens.count >= tolerantQuoteWords
                && quoteMatch(quoteTokens, in: sourceTokens).covered >= needed
        }
    }

    /// A quote needs at least this many words before a changed word is forgiven; a shorter one must match exactly.
    static let tolerantQuoteWords = 6
    /// The share of a long quote's words that must be the source's text (`quoteMatch`).
    static let quoteCoverage = 0.8
    /// The shortest run of words that counts toward `quoteMatch`: single common words ("die", "and") prove nothing.
    static let minimumQuoteRun = 3

    /// How much of `quote` `source` holds: `covered` is the most of the quote's tokens that runs of at least
    /// `minimumQuoteRun` tokens can cover, the runs following each other in the same order in the quote and in the
    /// source; `longest` is the longest run the two share. Dynamic programming over both token lists, so a short
    /// run late in the source never hides two earlier ones; quotes and excerpts are a few hundred tokens at most.
    static func quoteMatch(_ quote: [Substring], in source: [Substring]) -> (covered: Int, longest: Int) {
        let rows = quote.count + 1, columns = source.count + 1
        // run[i][j]: how many tokens match from quote[i] and source[j] on. best[i][j]: the most of quote[i...] that
        // runs within source[j...] cover.
        var run = [Int](repeating: 0, count: rows * columns)
        var best = [Int](repeating: 0, count: rows * columns)
        var longest = 0
        for i in stride(from: quote.count - 1, through: 0, by: -1) {
            for j in stride(from: source.count - 1, through: 0, by: -1) {
                let here = i * columns + j
                if quote[i] == source[j] { run[here] = run[here + columns + 1] + 1 }
                longest = max(longest, run[here])
                var value = max(best[here + columns], best[here + 1])
                if run[here] >= minimumQuoteRun {
                    for length in minimumQuoteRun...run[here] {
                        value = max(value, length + best[(i + length) * columns + j + length])
                    }
                }
                best[here] = value
            }
        }
        return (best[0], longest)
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
