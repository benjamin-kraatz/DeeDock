import Foundation
import Testing
@testable import DeeDock

/// When the Lookout panel tries to answer, and which answers it lets through: only answers whose quote and key value
/// are found in the results they cite.
struct LookoutAnswerRulesTests {
    @Test("Question words, a question mark or four words make a question, in English and German")
    func detector() {
        #expect(LookoutQuestionDetector.isQuestion("where was the flat"))
        #expect(LookoutQuestionDetector.isQuestion("wann ist der Termin"))
        #expect(LookoutQuestionDetector.isQuestion("Wie viel für Essen"))
        #expect(LookoutQuestionDetector.isQuestion("iban?"))
        #expect(LookoutQuestionDetector.isQuestion("tracking number for the parcel"))
        #expect(!LookoutQuestionDetector.isQuestion("lease"))
        #expect(!LookoutQuestionDetector.isQuestion("flat lease Berlin"))
        #expect(!LookoutQuestionDetector.isQuestion("   "))

        #expect(LookoutQuestionDetector.language(of: "where was the flat?") == .english)
        #expect(LookoutQuestionDetector.language(of: "wo war die Wohnung?") == .german)
        #expect(LookoutQuestionDetector.language(of: "wie viel hab ich für Essen ausgegeben") == .german)
        // "was" alone says nothing; the fallback decides.
        #expect(LookoutQuestionDetector.language(of: "was", fallback: .german) == .german)
    }

    @Test("An answer shows only when its quote and bold value are in a cited result")
    func verification() {
        let sources = ["CAFÉ HAFEN · Lunch menu 14,90 · TOTAL EUR 27,80", "Lindenstraße 14\n10969 Berlin"]
        func verify(answerable: Bool = true, sources cited: [Int], quote: String,
                    answer: String) -> LookoutAnswerCheck.Verdict {
            LookoutAnswerCheck.verify(LookoutAnswerDraft(answerable: answerable, sources: cited, quote: quote,
                                                         answer: answer), sources: sources)
        }

        // Case, quotation marks, whitespace and invalid or repeated numbers don't matter; citation markers go.
        let flat = verify(sources: [9, 2, 2], quote: "“LINDENSTRAßE 14  10969”", answer: "It was at **Lindenstraße 14** [2].")
        guard case .answered(let answer) = flat else {
            Issue.record("Expected an answer, got \(flat)")
            return
        }
        #expect(answer.sources == [2])
        #expect(answer.quoteSource == 0)
        #expect(answer.text.plain == "It was at Lindenstraße 14.")
        #expect(answer.text.value == "Lindenstraße 14")
        if case .answered = verify(sources: [1], quote: "total eur 27,80", answer: "You paid **27,80 €**.") {} else {
            Issue.record("A value written with a currency sign should still match")
        }
        // A value in the question's language passes on its numbers alone.
        if case .answered = verify(sources: [1], quote: "total eur 27,80", answer: "Du hast **27,80 Euro** bezahlt.") {} else {
            Issue.record("A translated value with the same numbers should still match")
        }

        // The model said no, cited nothing valid, quoted what isn't there, or made up the value.
        #expect(verify(answerable: false, sources: [1], quote: "TOTAL", answer: "") == .noAnswer)
        #expect(verify(sources: [3], quote: "TOTAL EUR", answer: "**27,80**") == .failedCheck)
        #expect(verify(sources: [1], quote: "TOTAL EUR 31,00", answer: "**27,80**") == .failedCheck)
        #expect(verify(sources: [1], quote: "TO", answer: "**27,80**") == .failedCheck)
        #expect(verify(sources: [1], quote: "TOTAL EUR 27,80", answer: "You paid **31,00 €**.") == .failedCheck)
        // A quote without a Markdown file's formatting is still the file's text.
        let markdown = ["## Nächste Schritte\nNächste Schritte sind klarere `ORG`/`OTH`-Richtlinien."]
        #expect(LookoutAnswerCheck.quoteSource("klarere ORG/OTH-Richtlinien", cited: [1], sources: markdown) == 0)
        #expect(LookoutAnswerCheck.quoteSource("klarere ORG-Richtlinien", cited: [1], sources: markdown) == nil)
        // A long quote with a word the model changed is still the source's text; a paraphrase isn't.
        let paper = ["mit 0,738 Micro-F1 nahezu vollständig erhalten bleibt. Nächste Schritte sind klarere ORG/OTH-"
            + "Richtlinien für Technologieplattformen, mehr TIME- und LOC-Chatbeispiele sowie die Prüfung"]
        #expect(LookoutAnswerCheck.quoteSource("Nächste Schritte sind klarere ORG/OTH-Richtlinien für "
            + "Technologieplattformen, mehr TIME- und LOC-Chatbeispiele und die Prüfung", cited: [1], sources: paper) == 0)
        #expect(LookoutAnswerCheck.quoteSource("Als Nächstes braucht es bessere Regeln für Plattformen und mehr "
            + "Beispiele aus Chats", cited: [1], sources: paper) == nil)
        // A quote matches whole words, never part of one; and a later repeat of a phrase doesn't hide earlier runs.
        #expect(LookoutAnswerCheck.quoteSource("May", cited: [1], sources: ["Maybe tomorrow"]) == nil)
        #expect(LookoutAnswerCheck.quoteSource("The office opens promptly every weekday morning", cited: [1], sources: [
            "The office opens early every weekday morning. Later the office opens promptly on request.",
        ]) == 0)
        // The digit runs must follow each other in one source, not be picked from anywhere in it.
        let meeting = ["Thursday 14:00 on the 30th"]
        #expect(LookoutAnswerCheck.valueAppears("Donnerstag um 14:00", in: meeting))
        #expect(!LookoutAnswerCheck.valueAppears("14:30", in: meeting))
        // Values match whole tokens, never part of a longer number.
        #expect(!LookoutAnswerCheck.valueAppears("€27.80", in: ["TOTAL €127.80"]))
        // The quote counts in any cited source; without a bold value only the quote is checked.
        if case .answered(let plain) = verify(sources: [1, 2], quote: "10969 Berlin", answer: "In Berlin.") {
            #expect(plain.quoteSource == 1)
            #expect(plain.text.value == "In Berlin.")
        } else {
            Issue.record("Expected an answer without a bold value")
        }
    }

    @Test("A long passage is cut around the hit's snippet, even when a question word comes earlier")
    func passageWindow() {
        let filler = String(repeating: "Bitte beachten Sie die folgenden Hinweise zu Ihrem Antrag. ", count: 30)
        let passage = "Welche Unterlagen fehlen? " + filler
            + "Reichen Sie den ausgefüllten Antwortvordruck bitte bis 12.11.2026 bei Ihrem Amt ein. " + filler
        let excerpt = LookoutAnswerPrompt.excerpt(of: passage, around: "welche frist habe ich",
                                                  focus: "…ausgefüllten Antwortvordruck bitte bis 12.11.2026 bei…",
                                                  limit: 600)
        #expect(excerpt.contains("bis 12.11.2026"))
        #expect(excerpt.count <= 602)
    }
}
