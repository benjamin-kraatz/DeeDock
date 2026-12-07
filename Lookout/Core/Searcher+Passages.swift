import Foundation

nonisolated extension Searcher {
    /// The text of each segment in `segments` (segment ID → the path of the file the hit named) as it's written (a
    /// PDF page, a chunk of a document, the text read in a picture), for the Lookout panel's answers, which need more
    /// than a result's one-line snippet.
    ///
    /// Left out: segments without text (a picture without words), name rows (their text is the file's name and
    /// folders, not what's inside), and a segment that no longer belongs to the file the hit named. The index may
    /// have re-read the file, and reused the ID for another file's segment, since the search ran.
    ///
    /// - Throws: SQLite errors.
    func passageTexts(segments: [Int64: String]) throws -> [Int64: String] {
        guard !segments.isEmpty else { return [:] }
        var texts: [Int64: String] = [:]
        // `original` holds the text as written only where normalizing changed it; `body` otherwise.
        try store.db.query("""
            SELECT fts.rowid, coalesce(fts.original, fts.body), files.path FROM fts
            JOIN segments ON segments.id = fts.rowid JOIN files ON files.id = segments.file
            WHERE fts.rowid IN (\(segments.keys.map(String.init).joined(separator: ","))) AND segments.kind != 'name'
            """) { row in
            let id = row.int(0)
            guard let text = row.text(1), !text.isEmpty, row.text(2) == segments[id] else { return }
            texts[id] = text
        }
        return texts
    }
}
