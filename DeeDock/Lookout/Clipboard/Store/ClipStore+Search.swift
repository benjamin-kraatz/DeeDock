import Foundation

extension ClipStore {
    /// Searches the live clips by meaning (when the request has a vector) and by words, ranked as `ClipRanking`
    /// describes, best first and split into strong and weak.
    ///
    /// Meaning is scored over every live clip with a vector, whatever `request.kinds` says, so the scale doesn't shift
    /// with the scope; the kinds filter the ranked list.
    ///
    /// - Throws: `Failure.closed`, or SQLite errors.
    func search(_ request: ClipSearchRequest) throws -> ClipSearchResults {
        let db = try liveDatabase()
        let units = Searcher.units(request.text)
        let terms = Array(NSOrderedSet(array: units.flatMap(\.words))) as? [String] ?? []

        // Meaning.
        var vectorIDs: [ClipID] = []
        var cosines: [Float] = []
        var modality: [Modality] = []
        if let vector = request.vector, vector.count == Vectors.dimension {
            let pool = try loadedVectors()
            vectorIDs = pool.ids
            cosines = pool.cosines(vector)
            modality = pool.modality
        }

        // Words: the share of the query's units each clip has, every unit counting the same. (Lookout weighs rarer
        // words more over thousands of files; over a few hundred clips that weight is mostly noise.)
        var coverage: [ClipID: Double] = [:]
        let patterns = Searcher.patterns(units, prefixLast: request.prefixLast)
        for pattern in patterns {
            var matched = Set<ClipID>()
            try db.query("""
                SELECT c.id FROM clip_words JOIN clips c ON c.id = clip_words.rowid
                WHERE clip_words MATCH ? AND c.deleted_at IS NULL
                """, [.text(pattern)]) { matched.insert($0.int(0)) }
            for id in matched { coverage[id, default: 0] += 1 / Double(patterns.count) }
        }

        let ranked = ClipRanking.rank(vectorIDs: vectorIDs, cosines: cosines, modality: modality, coverage: coverage,
                                      isLookup: Searcher.isLookup(units: units), queryIsPicture: request.queryIsPicture)
            .filter { !request.excluding.contains($0.id) }
        let clips = try summaries(ranked.map(\.id))
        let hits = ranked.compactMap { scored -> ClipHit? in
            guard let clip = clips[scored.id], request.kinds?.contains(clip.kind) ?? true else { return nil }
            return ClipHit(clip: clip, score: scored.score, match: scored.match)
        }.prefix(max(request.limit, 0))
        return ClipSearchResults(hits: Array(hits), strongCount: ClipRanking.strongCount(hits.map(\.score)),
                                 usedMeaning: !cosines.isEmpty, terms: terms)
    }

    /// The loaded vectors, loading them first when they aren't.
    private func loadedVectors() throws -> ClipVectorPool {
        if let vectorPool { return vectorPool }
        let db = try liveDatabase()
        var ids: [ClipID] = [], kinds: [ClipKind] = [], modality: [Modality] = [], matrix: [Float] = []
        try db.query("SELECT id, kind, vec FROM clips WHERE deleted_at IS NULL AND vec_state = ?",
                     [.int(ClipVectorState.done.rawValue)]) { row in
            guard let blob = row.blob(2), let vector = ClipVectorPool.floats(fromHalfBlob: blob) else { return }
            let kind = ClipKind(rawValue: row.text(1) ?? "") ?? .text
            ids.append(row.int(0))
            kinds.append(kind)
            modality.append(kind == .picture ? .image : .text)
            matrix += vector
        }
        let pool = ClipVectorPool(ids: ids, kinds: kinds, modality: modality, matrix: matrix)
        vectorPool = pool
        return pool
    }
}
