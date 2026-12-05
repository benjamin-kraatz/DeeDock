import Foundation

/// How clip search ranks, in one place. It follows Lookout's file search (`Searcher`, `LookoutRanking`): meaning on
/// this query's own scale, plus `wordWeight × coverage^1.5` for the share of the query's words a clip has; a clip
/// qualifies by standing out in meaning (`LookoutRanking.zGate`) or by having at least half the words
/// (`LookoutRanking.wordGate`); hits under `LookoutRanking.strongRatio` × the top one are weak.
///
/// What's new is the small pool. Standardizing cosines needs enough vectors to have a meaningful average and spread;
/// a fresh Clipboard has a handful, and the best of five unrelated clips would always stand two deviations out. Below
/// `minimumPoolForStandardizing` vectors, a clip's meaning is measured against an absolute cosine gate instead and
/// put on the same scale: `zGate + (cosine − gate) / absoluteScale`. The gates are unmeasured first guesses, from
/// `Modality`'s note that relevant text segments score 0.75–0.86 and pictures 0.67–0.78 against a query; tune them on
/// real clips.
nonisolated enum ClipRanking {
    /// Fewer vectors than this rank against `textGate`/`pictureGate` rather than the pool's own spread.
    static let minimumPoolForStandardizing = 30
    /// The cosine a text clip needs against a typed query when the pool is small.
    static let textGate = 0.75
    /// The cosine a picture clip needs against a typed query when the pool is small.
    static let pictureGate = 0.67
    /// The cosine any clip needs against a picture query when the pool is small: a picture's cosines to pictures run
    /// far above a sentence's (`Searcher.blend`).
    static let pictureQueryGate = 0.80
    /// Cosine per unit of the z-like scale in a small pool: 0.06 above the gate counts like two more deviations.
    static let absoluteScale = 0.03

    /// A picture clip with at least this many characters of text read in it is sized as a screenshot for the
    /// encoder (`QueryPicture`); others as a photo.
    static let screenshotTextLength: Int64 = 40

    /// One clip's place in a search.
    struct Scored: Equatable, Sendable {
        let id: ClipID
        let score: Double
        let match: ClipMatch
    }

    /// Ranks clips by meaning and words, best first; equal scores keep the order of `vectorIDs` then of `coverage`'s
    /// IDs sorted descending (newer clips have higher IDs).
    ///
    /// - Parameters:
    ///   - vectorIDs: The clips with a vector, in the order of `cosines` and `modality`.
    ///   - cosines: Each one's cosine with the query vector; empty for a search by words only.
    ///   - modality: Each one's modality (`.text` or `.image`).
    ///   - coverage: The share of the query's words each clip has, 0…1, for the clips that have any.
    ///   - isLookup: The query is codes or numbers (`Searcher.isLookup(units:)`): words count double, meaning half.
    ///   - queryIsPicture: The vector is a picture's.
    static func rank(vectorIDs: [ClipID], cosines: [Float], modality: [Modality], coverage: [ClipID: Double],
                     isLookup: Bool, queryIsPicture: Bool) -> [Scored] {
        let meaning = meaningScores(cosines: cosines, modality: modality, queryIsPicture: queryIsPicture)
        var best: [ClipID: Double] = [:]
        for (index, id) in vectorIDs.enumerated() where index < meaning.count {
            best[id] = meaning[index]
        }
        let (meaningWeight, wordsWeight) = isLookup
            ? (LookoutRanking.lookupMeaningWeight, LookoutRanking.wordWeight * LookoutRanking.lookupWordFactor)
            : (1.0, LookoutRanking.wordWeight)

        var order: [ClipID] = vectorIDs
        order += coverage.keys.filter { best[$0] == nil }.sorted(by: >)
        var scored: [Scored] = []
        for id in order {
            let z = best[id], share = coverage[id] ?? 0
            let byMeaning = (z ?? -.infinity) >= LookoutRanking.zGate
            let byWords = share >= LookoutRanking.wordGate
            guard byMeaning || byWords else { continue }
            let score = meaningWeight * max(z ?? 0, 0)
                + wordsWeight * pow(share, LookoutRanking.coverageExponent)
            scored.append(Scored(id: id, score: score,
                                 match: byMeaning && byWords ? .both : byMeaning ? .meaning : .words))
        }
        // A stable sort: ties keep `order`.
        return scored.enumerated().sorted { a, b in
            a.element.score != b.element.score ? a.element.score > b.element.score : a.offset < b.offset
        }.map(\.element)
    }

    /// Each vector's meaning on this query's scale: standardized over the pool like Lookout's segments
    /// (`Searcher.meaning`) when it is big enough, else measured against the absolute gates (see the type's note).
    static func meaningScores(cosines: [Float], modality: [Modality], queryIsPicture: Bool) -> [Double] {
        guard !cosines.isEmpty else { return [] }
        if cosines.count >= minimumPoolForStandardizing {
            return Searcher.meaning(cosines, modality)
        }
        return zip(cosines, modality).map { cosine, modality in
            let gate = queryIsPicture ? pictureQueryGate : modality == .image ? pictureGate : textGate
            return LookoutRanking.zGate + (Double(cosine) - gate) / absoluteScale
        }
    }

    /// How many of `scores` (best first) are strong: at least `ratio` × the top score.
    static func strongCount(_ scores: [Double], ratio: Double = LookoutRanking.strongRatio) -> Int {
        guard let top = scores.first, top > 0 else { return scores.count }
        return scores.prefix { $0 >= top * ratio }.count
    }
}
