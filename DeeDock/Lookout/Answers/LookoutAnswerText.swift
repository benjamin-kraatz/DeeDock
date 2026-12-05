import Foundation

/// An answer's text as the card shows it: plain runs and **bold** runs, nothing else (DEE-174).
///
/// The model is asked to wrap the key value in double asterisks and use no other formatting; whatever else it writes
/// is taken out here: inline code ticks, single-asterisk emphasis, headings, links (their words stay), and citation
/// markers like "[1]" (the card adds its own numbers). While the answer streams in, an unclosed "**" shows as plain
/// text, so a half-written value never flashes the marker.
nonisolated struct LookoutAnswerText: Equatable, Sendable {
    nonisolated struct Run: Equatable, Sendable {
        let text: String
        let isBold: Bool
    }

    let runs: [Run]

    init(runs: [Run]) { self.runs = runs }

    /// Parses `markdown` from the model.
    init(markdown: String) {
        var text = markdown
        for (pattern, template) in Self.cleanups {
            text = text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        text = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        var runs: [Run] = []
        let parts = text.components(separatedBy: "**")
        for (index, part) in parts.enumerated() {
            // Odd parts sit between a pair of markers; the last part of an unclosed pair is plain.
            let closed = index < parts.count - 1 || parts.count % 2 == 1
            let isBold = index % 2 == 1 && closed
            let cleaned = part.replacingOccurrences(of: "*", with: "")
            guard !cleaned.isEmpty else { continue }
            if let last = runs.last, last.isBold == isBold {
                runs[runs.count - 1] = Run(text: last.text + cleaned, isBold: isBold)
            } else {
                runs.append(Run(text: cleaned, isBold: isBold))
            }
        }
        // Trim the ends, keeping the spaces between runs.
        if let first = runs.first {
            runs[0] = Run(text: String(first.text.drop(while: \.isWhitespace)), isBold: first.isBold)
        }
        if let last = runs.last {
            runs[runs.count - 1] = Run(text: String(last.text.reversed().drop(while: \.isWhitespace).reversed()),
                                       isBold: last.isBold)
        }
        self.runs = runs.filter { !$0.text.isEmpty }
    }

    /// The whole answer without formatting.
    var plain: String { runs.map(\.text).joined() }

    /// The bold values, trimmed, in order.
    var boldValues: [String] {
        runs.filter(\.isBold).map { $0.text.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// What Copy and Paste put in: the first bold value, or the whole answer when nothing is bold.
    var value: String { boldValues.first ?? plain }

    var isEmpty: Bool { plain.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Regular expressions applied in order, with their replacement templates.
    private static let cleanups: [(String, String)] = [
        (#"\[([^\]]+)\]\([^)]*\)"#, "$1"),                         // [words](link) → words
        (#"\s*\[\s*\d+(\s*[,;–-]\s*\d+)*\s*\]"#, ""),               // [1], [1, 2], [1–3]
        (#"\s*【\s*\d+[^】]*】"#, ""),                               // 【1】
        (#"\s*\^\d+"#, ""),                                          // ^1
        ("`", ""),
        (#"(?m)^\s*#+\s*"#, ""),                                     // headings
        ("__", ""),
    ]
}
