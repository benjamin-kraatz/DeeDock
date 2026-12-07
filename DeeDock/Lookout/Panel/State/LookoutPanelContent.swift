import Foundation

/// Clipboard's state as the panel shows it.
nonisolated enum LookoutPanelClipboardState: Equatable, Sendable {
    case off, on, paused

    init(_ settings: ClipboardSettings) {
        self = !settings.isEnabled ? .off : settings.isPaused ? .paused : .on
    }

    var isOn: Bool { self != .off }
}

/// One group of rows in the Lookout panel's list, under its header: strong rows, then the ones folded under "Weaker …
/// matches".
nonisolated struct LookoutPanelSection: Identifiable, Equatable, Sendable {
    nonisolated enum Kind: String, Hashable, Sendable {
        /// "Recent clips", for an empty query.
        case recent
        /// "Clipboard": clips that match.
        case clipboard
        /// "Files · names": Spotlight's name results.
        case names
        /// "Files · by meaning": Lookout's content hits.
        case meaning
    }

    let kind: Kind
    var strong: [LookoutPanelItem]
    var weak: [LookoutPanelItem] = []

    var id: Kind { kind }
    var isEmpty: Bool { strong.isEmpty && weak.isEmpty }
}

/// Everything the list shows for one state of the panel, built by `assemble` from the latest results. Pure, so the
/// sections, their order, the scope filter and the counts are testable without a panel.
nonisolated struct LookoutPanelContent: Equatable, Sendable {
    /// What `assemble` reads.
    struct Input: Equatable, Sendable {
        /// No words and no chip: recent clips and suggestions instead of results.
        var isEmptyQuery = true
        /// A "Search with this" chip is in the field: names aren't searched.
        var hasChip = false
        var scope: LookoutPanelScope = .all
        var clipboard: LookoutPanelClipboardState = .off
        /// Clipboard's newest clips, newest first.
        var recent: [ClipSummary] = []
        var clips: ClipSearchResults = .empty
        var names: [HubFileItem] = []
        var meaningStrong: [LookoutHit] = []
        var meaningWeak: [LookoutHit] = []
        /// Copies apps marked as private since capture started.
        var skippedPrivate = 0
    }

    /// How many rows "Recent clips" lists.
    static let recentCount = 6
    /// The most rows "Files · names" lists. Spotlight finds up to 200 names (`HubFileSearch.limit`); the panel shows
    /// the best few, as a launcher does, and the Hub's Files tab lists them all. Every row is a live view, so a long
    /// list costs on every keystroke and every move of the selection.
    static let nameCount = 8

    /// The sections, in list order. A section in the list always has its header, even with no rows ("No clips
    /// match."), except "Files · names", which shows only when it has rows.
    var sections: [LookoutPanelSection] = []
    /// Clipboard is off and the scope shows clips: the promo card takes the Clipboard section's place.
    var showsClipboardPromo = false
    /// The "N copies marked private by the app, not kept" line under recent clips; 0 hides it.
    var skippedPrivate = 0
    /// The suggestion chips under an empty query.
    var showsSuggestions = false
    /// Each scope pill's count; nil for an empty query, whose pills show none.
    var counts: [LookoutPanelScope: Int]?

    static func assemble(_ input: Input) -> LookoutPanelContent {
        var content = LookoutPanelContent()
        let scope = input.scope
        let keep: (LookoutPanelItem) -> Bool = { !scope.picturesOnly || $0.isPicture }

        if input.isEmptyQuery {
            if scope.showsClips {
                if input.clipboard.isOn {
                    let recent = input.recent.prefix(recentCount).map { LookoutPanelItem.clip($0, match: nil) }
                    content.sections.append(LookoutPanelSection(kind: .recent, strong: recent.filter(keep)))
                    content.skippedPrivate = input.skippedPrivate
                } else if scope != .pictures {
                    content.showsClipboardPromo = true
                }
            }
            content.showsSuggestions = !input.hasChip
            return content
        }

        let clipStrong = input.clips.strong.map { LookoutPanelItem.clip($0.clip, match: $0.match) }.filter(keep)
        let clipWeak = input.clips.weak.map { LookoutPanelItem.clip($0.clip, match: $0.match) }.filter(keep)
        let allNames = input.hasChip ? [] : input.names.map(LookoutPanelItem.name)
        let names = Array(allNames.filter(keep).prefix(nameCount))
        // A file both found by name and by meaning shows once, among the names.
        let namePaths = Set(names.compactMap(\.filePath))
        let notNamed: (LookoutPanelItem) -> Bool = { item in item.filePath.map { !namePaths.contains($0) } ?? true }
        let meaningStrong = input.meaningStrong.map(LookoutPanelItem.lookout).filter(keep).filter(notNamed)
        let meaningWeak = input.meaningWeak.map(LookoutPanelItem.lookout).filter(keep).filter(notNamed)

        let clipCount = input.clipboard.isOn ? clipStrong.count + clipWeak.count : 0
        let fileCount = names.count + meaningStrong.count + meaningWeak.count
        // What the Pictures scope lists: its own eight picture names, and the meaning hits it doesn't name. Counted
        // from the input, not from the sections above, which dedupe against the first eight names of any kind.
        let pictureNamePaths = Set(allNames.filter(\.isPicture).prefix(nameCount).compactMap(\.filePath))
        let pictureMeaning = (input.meaningStrong + input.meaningWeak).map(LookoutPanelItem.lookout)
            .filter { $0.isPicture && $0.filePath.map { !pictureNamePaths.contains($0) } ?? true }
        let pictureCount = (input.clipboard.isOn ? (clipStrong + clipWeak).filter(\.isPicture).count : 0)
            + pictureNamePaths.count + pictureMeaning.count
        content.counts = [.all: clipCount + fileCount, .clipboard: clipCount, .files: fileCount,
                          .pictures: pictureCount]

        if scope.showsClips {
            if input.clipboard.isOn {
                content.sections.append(LookoutPanelSection(kind: .clipboard, strong: clipStrong, weak: clipWeak))
            } else if scope != .pictures {
                content.showsClipboardPromo = true
            }
        }
        if scope.showsFiles {
            if !names.isEmpty { content.sections.append(LookoutPanelSection(kind: .names, strong: names)) }
            content.sections.append(LookoutPanelSection(kind: .meaning, strong: meaningStrong, weak: meaningWeak))
        }
        return content
    }

    /// The selectable rows in list order: each section's strong rows, then its weaker ones while its fold is open.
    func rows(expanded: Set<LookoutPanelSection.Kind>) -> [LookoutPanelItem] {
        sections.flatMap { $0.strong + (expanded.contains($0.kind) ? $0.weak : []) }
    }

    /// The section holding `id`, whether it's folded among the weaker rows, and its 1-based rank there.
    func position(of id: LookoutPanelItemID) -> (section: LookoutPanelSection.Kind, isWeak: Bool, rank: Int)? {
        for section in sections {
            if let index = section.strong.firstIndex(where: { $0.id == id }) { return (section.kind, false, index + 1) }
            if let index = section.weak.firstIndex(where: { $0.id == id }) { return (section.kind, true, index + 1) }
        }
        return nil
    }
}
