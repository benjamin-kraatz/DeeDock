import Foundation

nonisolated extension Searcher {
    /// The text of each of `segmentIDs` as it's written (a PDF page, a chunk of a document, the text read in a
    /// picture), for the Lookout panel's answers, which need more than a result's one-line snippet. Segments without
    /// text (a name row, a picture without words) are left out.
    ///
    /// - Throws: SQLite errors.
    func passageTexts(segmentIDs: [Int64]) throws -> [Int64: String] {
        guard !segmentIDs.isEmpty else { return [:] }
        var texts: [Int64: String] = [:]
        // `original` holds the text as written only where normalizing changed it; `body` otherwise.
        try store.db.query("""
            SELECT rowid, coalesce(original, body) FROM fts
            WHERE rowid IN (\(segmentIDs.map(String.init).joined(separator: ",")))
            """) { row in
            if let text = row.text(1), !text.isEmpty { texts[row.int(0)] = text }
        }
        return texts
    }
}
