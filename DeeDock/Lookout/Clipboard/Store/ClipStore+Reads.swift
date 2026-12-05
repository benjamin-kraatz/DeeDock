import Foundation

/// A picture clip waiting for its text to be read.
nonisolated struct ClipOCRJob: Sendable {
    let id: ClipID
    let pictureURL: URL
}

/// A clip waiting for its meaning vector.
nonisolated struct ClipEmbeddingJob: Sendable {
    let id: ClipID
    let kind: ClipKind
    /// What the text model embeds (framed with `Prompts.document`), for text and files.
    let text: String
    /// The stored picture, for a picture.
    let pictureURL: URL?
    /// The picture has text in it: it's sized as a screenshot (`QueryPicture`), as the indexer sizes screenshots.
    let looksLikeScreenshot: Bool
}

extension ClipStore {
    /// The columns `summary(from:)` reads, in order.
    static let summaryColumns = """
        id, kind, substr(text, 1, 400), substr(ocr, 1, 200), source_bundle, source_name, copied_at, first_copied_at,
        pinned, length, truncated, width, height, picture, vec_state
        """

    func summary(from row: Database.Statement) -> ClipSummary {
        let kind = ClipKind(rawValue: row.text(1) ?? "") ?? .text
        let picture = row.text(13)
        let size = row.isNull(11) || row.isNull(12)
            ? nil : ClipSummary.PixelSize(width: Int(row.int(11)), height: Int(row.int(12)))
        return ClipSummary(
            id: row.int(0), kind: kind, preview: row.text(2) ?? "", ocrPreview: row.text(3),
            source: ClipboardSource(bundleID: row.text(4), name: row.text(5)),
            copiedAt: Date(timeIntervalSince1970: row.double(6)),
            firstCopiedAt: Date(timeIntervalSince1970: row.double(7)),
            isPinned: row.int(8) != 0, length: Int(row.int(9)), isTruncated: row.int(10) != 0, pixelSize: size,
            pictureURL: picture.map(pictureURL), thumbnailURL: picture.map(thumbnailURL),
            hasVector: row.int(14) == ClipVectorState.done.rawValue)
    }

    /// The live clips, last copied first.
    ///
    /// - Parameter kinds: Only these kinds; nil for all.
    func recent(limit: Int, kinds: Set<ClipKind>? = nil) throws -> [ClipSummary] {
        let db = try liveDatabase()
        var condition = ""
        var values: [SQLValue] = []
        if let kinds {
            condition = " AND kind IN (\(kinds.map { _ in "?" }.joined(separator: ", ")))"
            values = kinds.map { .text($0.rawValue) }
        }
        var clips: [ClipSummary] = []
        try db.query("""
            SELECT \(Self.summaryColumns) FROM clips WHERE deleted_at IS NULL\(condition)
            ORDER BY copied_at DESC, id DESC LIMIT \(max(limit, 0))
            """, values) { clips.append(summary(from: $0)) }
        return clips
    }

    /// The live clips among `ids`, keyed by ID.
    func summaries(_ ids: some Collection<ClipID>) throws -> [ClipID: ClipSummary] {
        guard !ids.isEmpty else { return [:] }
        let db = try liveDatabase()
        var found: [ClipID: ClipSummary] = [:]
        try db.query("""
            SELECT \(Self.summaryColumns) FROM clips
            WHERE deleted_at IS NULL AND id IN (\(ids.map { String($0) }.joined(separator: ",")))
            """) {
            let clip = summary(from: $0)
            found[clip.id] = clip
        }
        return found
    }

    /// A live clip with its full text and the text read in it; nil when there's no such clip (or it was deleted).
    func detail(_ id: ClipID) throws -> ClipDetail? {
        let db = try liveDatabase()
        var detail: ClipDetail?
        try db.query("SELECT \(Self.summaryColumns), text, ocr FROM clips WHERE id = ? AND deleted_at IS NULL",
                     [.int(id)]) {
            detail = ClipDetail(summary: summary(from: $0), text: $0.text(15) ?? "", ocrText: $0.text(16))
        }
        return detail
    }

    /// How many clips are kept, and how much space the folder takes (database and pictures).
    func storage() throws -> (clips: Int, bytes: Int64) {
        let db = try liveDatabase()
        var count = 0
        try db.query("SELECT COUNT(*) FROM clips WHERE deleted_at IS NULL") { count = Int($0.int(0)) }
        var bytes: Int64 = 0
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        if let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys)) {
            for case let url as URL in files {
                guard let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true else { continue }
                bytes += Int64(values.totalFileAllocatedSize ?? 0)
            }
        }
        return (count, bytes)
    }

    /// The stored meaning vector of a live clip ("Search with this" on a clip), or nil while it has none.
    func storedVector(_ id: ClipID) throws -> [Float]? {
        let db = try liveDatabase()
        var vector: [Float]?
        try db.query("SELECT vec FROM clips WHERE id = ? AND deleted_at IS NULL AND vec_state = ?",
                     [.int(id), .int(ClipVectorState.done.rawValue)]) { row in
            vector = row.blob(0).flatMap(ClipVectorPool.floats(fromHalfBlob:))
        }
        return vector
    }

    // MARK: Work

    /// Picture clips whose text hasn't been read yet, newest first.
    func pendingOCR(limit: Int) throws -> [ClipOCRJob] {
        let db = try liveDatabase()
        var jobs: [ClipOCRJob] = []
        try db.query("""
            SELECT id, picture FROM clips
            WHERE kind = 'picture' AND ocr_done = 0 AND deleted_at IS NULL AND picture IS NOT NULL
            ORDER BY copied_at DESC LIMIT \(max(limit, 0))
            """) { jobs.append(ClipOCRJob(id: $0.int(0), pictureURL: pictureURL($0.text(1) ?? ""))) }
        return jobs
    }

    /// Clips waiting for a vector, newest first. Pictures wait until their text is read, which decides how they're
    /// sized.
    ///
    /// - Parameter kinds: The kinds the encoder can embed now (the picture reader may not be downloaded).
    func pendingEmbeddings(limit: Int, kinds: Set<ClipKind>) throws -> [ClipEmbeddingJob] {
        guard !kinds.isEmpty else { return [] }
        let db = try liveDatabase()
        var jobs: [ClipEmbeddingJob] = []
        try db.query("""
            SELECT id, kind, substr(text, 1, \(ClipboardLimits.embeddedTextCharacters)), picture, length(ocr)
            FROM clips
            WHERE vec_state = ? AND ocr_done = 1 AND deleted_at IS NULL
              AND kind IN (\(kinds.map { "'\($0.rawValue)'" }.joined(separator: ", ")))
            ORDER BY copied_at DESC LIMIT \(max(limit, 0))
            """, [.int(ClipVectorState.waiting.rawValue)]) { row in
            let kind = ClipKind(rawValue: row.text(1) ?? "") ?? .text
            jobs.append(ClipEmbeddingJob(
                id: row.int(0), kind: kind, text: row.text(2) ?? "", pictureURL: row.text(3).map(pictureURL),
                looksLikeScreenshot: row.int(4) >= ClipRanking.screenshotTextLength))
        }
        return jobs
    }
}
