import Foundation

/// What a clip search looks for (`ClipStore.search`, `LookoutClipboard.search`).
nonisolated struct ClipSearchRequest: Sendable, Equatable {
    /// The typed words; may be empty for a search with a picture alone.
    var text: String
    /// The query's meaning vector: `Prompts.query(text)` embedded (`LookoutQueryEncoding.embed(query:)`), a picture's
    /// (`embed(picture:)`), or a clip's stored one ("Search with this"). Nil searches by words only.
    var vector: [Float]?
    /// `vector` is a picture's: picture-to-picture similarity runs higher, so its gate differs (`ClipRanking`).
    var queryIsPicture = false
    /// Only these kinds (the panel's Pictures scope); nil for all.
    var kinds: Set<ClipKind>?
    /// The last word is still being typed: it matches as a prefix.
    var prefixLast = true
    /// Clips never to return: the clip searched with.
    var excluding: Set<ClipID> = []
    var limit = 40

    init(text: String, vector: [Float]? = nil, queryIsPicture: Bool = false, kinds: Set<ClipKind>? = nil,
         prefixLast: Bool = true, excluding: Set<ClipID> = [], limit: Int = 40) {
        self.text = text
        self.vector = vector
        self.queryIsPicture = queryIsPicture
        self.kinds = kinds
        self.prefixLast = prefixLast
        self.excluding = excluding
        self.limit = limit
    }
}

/// How a clip qualified.
nonisolated enum ClipMatch: String, Sendable, Equatable {
    case meaning, words, both
}

/// One clip found.
nonisolated struct ClipHit: Identifiable, Sendable, Equatable {
    let clip: ClipSummary
    /// Meaning plus words (`ClipRanking.score`). Only comparable within one search.
    let score: Double
    let match: ClipMatch

    var id: ClipID { clip.id }
}

/// What a clip search found, best first.
nonisolated struct ClipSearchResults: Sendable, Equatable {
    var hits: [ClipHit] = []
    /// How many of `hits` are strong: scoring at least `LookoutRanking.strongRatio` × the top hit. The panel lists
    /// them under Clipboard and folds the rest under "Weaker clip matches".
    var strongCount = 0
    /// Meaning took part (there was a vector and at least one clip has one).
    var usedMeaning = false
    /// The query's words as keyword search matched them, for marking matches in rows.
    var terms: [String] = []

    var strong: ArraySlice<ClipHit> { hits.prefix(strongCount) }
    var weak: ArraySlice<ClipHit> { hits.dropFirst(strongCount) }

    static let empty = ClipSearchResults()
}
