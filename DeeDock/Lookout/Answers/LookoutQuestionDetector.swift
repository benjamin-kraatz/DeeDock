import Foundation

/// The language an answer is written in, and the answer card's words with it: a German question gets a German answer
/// and a German card, whatever language DOKK runs in.
nonisolated enum LookoutAnswerLanguage: Equatable, Sendable {
    case english, german

    /// Where the card looks up its words (`LocalizedStringResource.locale`).
    var locale: Locale { Locale(identifier: self == .german ? "de" : "en") }

    /// The language named in English, for the model's instructions.
    var modelName: String { self == .german ? "German" : "English" }

    /// The person's first preferred language when it's German, else English: what an undecided question is read as.
    static var preferred: LookoutAnswerLanguage {
        let code = Locale.preferredLanguages.first.flatMap { Locale(identifier: $0).language.languageCode?.identifier }
        return code == "de" ? .german : .english
    }
}

/// Decides whether typed words are a question worth answering, and in which language (DEE-174).
///
/// Rules, not a model, so it costs nothing per keystroke: a question word at the start (English or German), a "?", or
/// four words or more. "flat lease" stays a search; "where was the flat" and "wann ist der Termin" are questions.
nonisolated enum LookoutQuestionDetector {
    /// Words that start a question. "was" counts in both languages; "wie viel" starts with "wie".
    static let questionWords: Set<String> = [
        // English
        "where", "when", "who", "whom", "whose", "what", "whats", "what's", "how", "which", "why",
        "did", "do", "does", "is", "was", "are", "were", "can", "could",
        // German
        "wo", "wann", "wer", "wen", "wem", "wessen", "wie", "welche", "welcher", "welches", "welchen", "welchem",
        "warum", "wieso", "weshalb", "wieviel", "wieviele", "woher", "wohin", "womit", "kann", "ist", "sind", "hab",
        "habe", "hatte", "gibt",
    ]

    /// How many words make anything a question: a short phrase is a search, a longer one is usually asked.
    static let minimumWords = 4

    /// Words that only German uses here. Words both languages share ("was", "in", "an", "die") count for neither.
    private static let germanWords: Set<String> = [
        "wo", "wann", "wer", "wen", "wem", "wessen", "wie", "welche", "welcher", "welches", "welchen", "welchem",
        "warum", "wieso", "weshalb", "wieviel", "wieviele", "woher", "wohin", "womit", "kann", "ist", "sind", "hab",
        "habe", "hatte", "gibt", "ich", "mein", "meine", "meinen", "meinem", "meiner", "du", "dein", "deine", "wir",
        "der", "das", "den", "dem", "des", "ein", "eine", "einen", "und", "oder", "nicht", "kein", "keine", "für",
        "mit", "von", "auf", "zu", "im", "am", "vom", "zum", "zur", "bei", "nach", "noch", "schon", "auch", "war",
        "waren", "wurde", "viel", "wohnung", "adresse", "nummer", "termin", "rechnung",
    ]

    private static let englishWords: Set<String> = [
        "where", "when", "who", "whom", "whose", "what", "whats", "what's", "how", "which", "why", "did", "do",
        "does", "is", "are", "were", "can", "could", "the", "my", "i", "you", "your", "we", "our", "a", "of", "to",
        "on", "for", "and", "or", "not", "with", "from", "at", "it", "this", "that", "much", "many", "flat",
        "address", "number", "meeting", "invoice",
    ]

    /// Whether `text` reads as a question: a question word first, a "?", or at least `minimumWords` words.
    static func isQuestion(_ text: String) -> Bool {
        let words = words(in: text)
        guard !words.isEmpty else { return false }
        return text.contains("?") || text.contains("¿") || questionWords.contains(words[0])
            || words.count >= minimumWords
    }

    /// The question's language: German when German words (or ä, ö, ü, ß) outnumber English ones, English when English
    /// ones do, `fallback` on a tie.
    static func language(of text: String, fallback: LookoutAnswerLanguage = .english) -> LookoutAnswerLanguage {
        let words = words(in: text)
        var german = words.filter(germanWords.contains).count
        let english = words.filter(englishWords.contains).count
        if text.lowercased().contains(where: { "äöüß".contains($0) }) { german += 1 }
        if german > english { return .german }
        if english > german { return .english }
        return fallback
    }

    /// Lowercased words, without the punctuation around them.
    private static func words(in text: String) -> [String] {
        text.lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map { $0.trimmingCharacters(in: .punctuationCharacters.union(.symbols)) }
            .filter { !$0.isEmpty }
    }
}
