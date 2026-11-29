import Foundation

/// Where the file chosen in a picker stood in Flix Pick's suggestions, for telling a placement
/// problem from a ranking problem (DEE-169).
///
/// A chosen file that was a row but picked elsewhere says the rail was overlooked; one that was a
/// candidate the confidence gate held back says the gate is too strict; one Flix knew but ranked
/// low, or never saw, says the ranking or the history is missing it. Only the ranks and the
/// ``Source`` are reported, never the path. Pure.
nonisolated struct FlixPickStanding: Equatable, Sendable {
    /// The four places a chosen file can be, best first, plus no known choice.
    nonisolated enum Source: Equatable, Sendable {
        /// A row the rail showed.
        case row
        /// Among the best candidates (``FlixPickSuggestions/ranked``), but not shown: held back by
        /// the confidence gate, or ranked below the rows.
        case candidate
        /// In Flix's history, but not among the best candidates.
        case history
        /// Flix's history does not list it.
        case untracked
        /// The picker closed with no known choice (cancelled, or confirmed in a way Flix Pick
        /// cannot see).
        case none
    }

    var source: Source
    /// The chosen file's 1-based place among the shown rows.
    var rowRank: Int?
    /// Its 1-based place among the best candidates, shown or not.
    var candidateRank: Int?

    /// - Parameters:
    ///   - chosen: The chosen file's standardized path, if known.
    ///   - rows: The shown rows' standardized paths, in order.
    ///   - ranked: The best candidates' standardized paths, in order.
    ///   - isInHistory: Whether Flix's history lists a standardized path; asked only when the file
    ///     is in neither list.
    init(chosen: String?, rows: [String], ranked: [String], isInHistory: (String) -> Bool) {
        guard let chosen else {
            self.init(source: .none)
            return
        }
        let rowRank = rows.firstIndex(of: chosen).map { $0 + 1 }
        let candidateRank = ranked.firstIndex(of: chosen).map { $0 + 1 }
        let source: Source = if rowRank != nil { .row }
            else if candidateRank != nil { .candidate }
            else if isInHistory(chosen) { .history }
            else { .untracked }
        self.init(source: source, rowRank: rowRank, candidateRank: candidateRank)
    }

    init(source: Source, rowRank: Int? = nil, candidateRank: Int? = nil) {
        self.source = source
        self.rowRank = rowRank
        self.candidateRank = candidateRank
    }
}
