import AppKit
import Observation

/// What the Lookout panel asks of the window that holds it. `LookoutPanelCoordinator` performs it; previews have none.
@MainActor
protocol LookoutPanelHost: AnyObject {
    /// Closes the panel, leaving the app in front as it is.
    func closePanel()
    /// Whether DOKK may send ⌘V to another app (Accessibility).
    var canPaste: Bool { get }
    /// The panel's current session: a new number each time it opens. A paste carries the session it started in.
    var session: Int { get }
    /// Whether the panel is still open in `session`: false once it started closing, or after it opened again.
    func isOpen(in session: Int) -> Bool
    /// Closes the panel, brings the app that was in front back if DOKK took its place, and sends it ⌘V. The pasteboard
    /// already holds what to paste; `changeCount` is its change count right after DOKK wrote it.
    ///
    /// ⌘V is sent only while everything still matches: the panel is still open in `session` when this is called,
    /// and right before sending, the app in front is the one the panel opened over and the pasteboard's change count
    /// is still `changeCount`. Otherwise nothing is sent, and what was written stays copied.
    func closeAndPaste(session: Int, changeCount: Int)
    /// Keeps the panel open while a window of DOKK's own takes the keyboard (the app picker), and lets it close on
    /// focus loss again afterwards.
    func holdOpen(_ hold: Bool)
    /// Closes the panel and opens Lookout's onboarding in the Hub.
    func setUpLookout()
}

/// The Lookout panel's state (DEE-174): the query and its chip, the scope, the results of four searches combined into
/// sections (`LookoutPanelContent`), the selection, the folds, the opt-in sheet and the toast. Views read it; the key
/// monitor and the views drive it through `perform(_:)` and the actions (`LookoutPanelModel+Actions`).
///
/// It runs its own searches, independent of the Hub's (`LookoutEngine.makeIndependentSearches`), so the panel and the
/// Files tab never fight over a query: Spotlight names (`HubFileSearch`), Lookout content (`LookoutSearch`), Lookout
/// with a picture or a file's vector (`LookoutPictureSearch`, for a chip), and clips (`LookoutClipboard`).
///
/// Main actor. Owned tasks: `clipTask` (the clip search), `toastTask` (the toast's timer), `detailTask` (the selected
/// clip's full text); `answers` owns the answer's. `panelDidClose()` cancels all of them and clears the query, the
/// chip, the sheet and the toast; a new query cancels the previous clip search and the pending answer.
@MainActor @Observable
final class LookoutPanelModel {
    /// How long the clip search waits after the last keystroke. Clips are searched in the app, so it's shorter than
    /// Lookout's 150 ms (`LookoutSearch.debounce`).
    nonisolated static let clipDebounce: Duration = .milliseconds(60)

    /// Where the panel's open and close animation stands.
    enum Phase: Equatable { case entering, shown, leaving }

    // MARK: State

    /// What's typed in the search field.
    var query = "" {
        didSet { if query != oldValue { searchDidChange(chipChanged: false) } }
    }
    /// "Search with this": the clip or file searched with instead of typed words.
    private(set) var chip: LookoutPanelChip?
    var scope: LookoutPanelScope = .all {
        didSet { if scope != oldValue { queryDidChange?() } }
    }
    /// The selected row; nil selects the first row.
    var selectedID: LookoutPanelItemID?
    /// Sections whose "Weaker … matches" fold is open.
    var expandedFolds: Set<LookoutPanelSection.Kind> = []
    /// The opt-in sheet ("Clipboard in Lookout") is up.
    var showsOptInSheet = false
    private(set) var toast: LookoutPanelToast?
    /// The latest clip search's results.
    var clipResults: ClipSearchResults = .empty
    /// The selected clip with its full text, once read (`loadSelectedDetail`).
    private(set) var selectedDetail: ClipDetail?
    var phase: Phase = .entering
    /// Bumped to put the keyboard focus in the search field.
    private(set) var focusRequest = 0
    /// Bumped whenever the strong results change; the answer card waits for them to settle (`answers`).
    private(set) var resultsRevision = 0
    /// Clips copied while the panel is open: they slide into "Recent clips".
    private(set) var freshClipIDs: Set<ClipID> = []

    /// The app in front when the panel opened, never translated: "Paste in TextEdit". Nil when unknown.
    var frontAppName: String?
    /// Read from the workspace when the panel opens (`LookoutPanelCoordinator`); previews set them.
    var reduceMotion = false
    var reduceTransparency = false

    // MARK: Dependencies

    let clipboard: LookoutClipboard
    @ObservationIgnored let engine: LookoutEngine
    let nameSearch: HubFileSearch
    let meaningSearch: LookoutSearch
    let similarSearch: LookoutPictureSearch
    @ObservationIgnored weak var host: (any LookoutPanelHost)?
    /// The answer card above the results: it sets `queryDidChange` and `pasteAnswer` (`LookoutPanelAnswers.attach`).
    let answers: LookoutPanelAnswers
    /// ⌥↩: pastes the answer card's answer. Returns false when there's no answer to paste.
    @ObservationIgnored var pasteAnswer: (() -> Bool)?
    /// Called after the query, the chip or the scope changed, before results arrive: the answer card cancels a pending
    /// answer.
    @ObservationIgnored var queryDidChange: (() -> Void)?

    @ObservationIgnored var clipTask: Task<Void, Never>?
    @ObservationIgnored var toastTask: Task<Void, Never>?
    @ObservationIgnored private var detailTask: Task<Void, Never>?
    /// The chip the picture search last searched with, so typing beside it only updates the words.
    @ObservationIgnored var searchedChip: LookoutPanelChip?
    /// The clips in `clipboard.recent` when the panel opened, to tell new copies from old.
    @ObservationIgnored private var knownRecentIDs: Set<ClipID> = []
    @ObservationIgnored let appPicker = ClipboardAppPicker()
    /// Times the panel's open, typing and frames, and logs a summary when it closes (`LookoutPanelPerf`).
    @ObservationIgnored let perf = LookoutPanelPerf()

    // MARK: Caches

    /// `content` as last built, with what it was built from.
    private struct ContentCache {
        let input: LookoutPanelContent.Input
        let chipID: LookoutPanelItemID?
        let content: LookoutPanelContent
        let generation: Int
    }

    /// `rows` for one `content` and set of open folds, with each row's position by its identity.
    private struct RowIndex {
        let generation: Int
        let expanded: Set<LookoutPanelSection.Kind>
        let rows: [LookoutPanelItem]
        let positions: [LookoutPanelItemID: Int]
    }

    @ObservationIgnored private var contentCache: ContentCache?
    @ObservationIgnored private var contentGeneration = 0
    @ObservationIgnored private var rowsCache: RowIndex?

    // MARK: Preview data

    /// A preview: typing never starts a search, and the pinned results below stand in for the searches' own.
    @ObservationIgnored var isPreview = false
    /// Pinned results for previews: they replace the searches' own.
    @ObservationIgnored var previewNames: [HubFileItem]?
    @ObservationIgnored var previewMeaning: (strong: [LookoutHit], weak: [LookoutHit])?
    @ObservationIgnored var previewDetails: [ClipID: ClipDetail] = [:]
    @ObservationIgnored var previewLookoutStatus: LookoutStatus?

    /// - Parameter answerer: answers questions; nil is Apple's on-device model (`LookoutOnDeviceAnswerer`).
    init(clipboard: LookoutClipboard, engine: LookoutEngine, answerer: (any LookoutAnswering)? = nil) {
        self.clipboard = clipboard
        self.engine = engine
        answers = LookoutPanelAnswers(answerer: answerer ?? LookoutOnDeviceAnswerer())
        nameSearch = HubFileSearch()
        let searches = engine.makeIndependentSearches()
        meaningSearch = searches.search
        similarSearch = searches.pictureSearch
        // The panel reports its own events (`lookout_panel_action`); the Files tab's picture events stay the Hub's.
        similarSearch.sendAnalytics = { _ in }
        similarSearch.countAnalytics = { _ in }
        answers.attach(to: self)
    }

    // MARK: Derived

    var clipboardState: LookoutPanelClipboardState { LookoutPanelClipboardState(clipboard.settings) }
    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isEmptyQuery: Bool { chip == nil && trimmedQuery.isEmpty }

    /// Spotlight's name results for the query.
    var names: [HubFileItem] { previewNames ?? nameSearch.results }

    /// Lookout's file hits: the content search's for typed words and a text clip's chip, the similar search's for a
    /// picture or file chip (`LookoutPanelChip.searchesFilesBySimilarity`, as `searchDidChange` started them).
    var meaning: (strong: [LookoutHit], weak: [LookoutHit], terms: [String]) {
        if let previewMeaning { return (previewMeaning.strong, previewMeaning.weak, clipResults.terms) }
        if chip?.searchesFilesBySimilarity == true {
            let results = similarSearch.results
            return (results.groups.flatMap(\.strong), results.groups.flatMap(\.weak), results.terms)
        }
        let results = meaningSearch.results
        return (results.strong, results.weak, results.terms)
    }

    /// The words to mark in rows and the preview.
    var highlightTerms: [String] { clipResults.terms.isEmpty ? meaning.terms : clipResults.terms }

    /// The list as it is now.
    ///
    /// Read many times per redraw (the list, each section, the preview, the hints, the key router), so it's built
    /// once per change of what it reads and kept (`contentCache`). Reading the inputs still registers them with
    /// Observation, so views redraw when any of them changes.
    var content: LookoutPanelContent {
        let meaning = meaning
        var input = LookoutPanelContent.Input()
        input.isEmptyQuery = isEmptyQuery
        input.hasChip = chip != nil
        input.scope = scope
        input.clipboard = clipboardState
        input.recent = clipboard.recent
        input.clips = clipResults
        input.names = names
        input.meaningStrong = meaning.strong
        input.meaningWeak = meaning.weak
        input.skippedPrivate = clipboard.skipped.markedPrivate
        let chipID = chip?.itemID
        if let cache = contentCache, cache.input == input, cache.chipID == chipID { return cache.content }
        var content = LookoutPanelContent.assemble(input)
        // The item searched with never lists itself.
        if let chipID {
            for index in content.sections.indices {
                content.sections[index].strong.removeAll { $0.id == chipID }
                content.sections[index].weak.removeAll { $0.id == chipID }
            }
        }
        contentGeneration += 1
        contentCache = ContentCache(input: input, chipID: chipID, content: content, generation: contentGeneration)
        return content
    }

    /// The selectable rows in list order, with where each one is, kept while `content` and the folds stay the same.
    /// A file row's identity is string work on its path, so it's worked out once here rather than for every row
    /// each time a view asks whether its row is selected.
    private var rowIndex: RowIndex {
        _ = content
        let expanded = expandedFolds
        if let rowsCache, rowsCache.generation == contentGeneration, rowsCache.expanded == expanded { return rowsCache }
        let rows = contentCache?.content.rows(expanded: expanded) ?? []
        var positions: [LookoutPanelItemID: Int] = [:]
        for (offset, row) in rows.enumerated() where positions[row.id] == nil { positions[row.id] = offset }
        let index = RowIndex(generation: contentGeneration, expanded: expanded, rows: rows, positions: positions)
        rowsCache = index
        return index
    }

    /// The selectable rows in list order.
    var rows: [LookoutPanelItem] { rowIndex.rows }

    /// The selected row: `selectedID` while it's listed, else the first row.
    var selectedItem: LookoutPanelItem? {
        let index = rowIndex
        if let selectedID, let position = index.positions[selectedID] { return index.rows[position] }
        return index.rows.first
    }

    /// Lookout's file search can't run: not set up, or off.
    var lookoutStatus: LookoutStatus { previewLookoutStatus ?? engine.status }

    // MARK: Selection

    func select(_ item: LookoutPanelItem) {
        selectedID = item.id
    }

    /// ↑/↓: moves the selection by `delta` rows, stopping at the ends.
    func moveSelection(by delta: Int) {
        let index = rowIndex
        guard !index.rows.isEmpty else { return }
        let current = selectedID.flatMap { index.positions[$0] } ?? 0
        selectedID = index.rows[min(max(current + delta, 0), index.rows.count - 1)].id
    }

    /// Opens or closes a section's "Weaker … matches". Closing it while a weaker row is selected moves the selection
    /// to the first row.
    func toggleFold(_ kind: LookoutPanelSection.Kind) {
        if expandedFolds.contains(kind) {
            expandedFolds.remove(kind)
            if let id = selectedID, content.position(of: id)?.isWeak == true { selectedID = nil }
        } else {
            expandedFolds.insert(kind)
        }
    }

    /// Moves to `scope` (a pill click, ⇥) and selects its first row.
    func setScope(_ scope: LookoutPanelScope) {
        guard scope != self.scope else { return }
        self.scope = scope
        selectedID = nil
    }

    // MARK: Chip

    /// Puts `chip` in the field and searches with it; the typed words are cleared.
    func setChip(_ chip: LookoutPanelChip) {
        self.chip = chip
        selectedID = nil
        expandedFolds = []
        if query.isEmpty { searchDidChange(chipChanged: true) } else { query = "" }
        requestFocus()
    }

    /// Takes the chip out of the field (✕, ⌫ in an empty field, Esc).
    func removeChip() {
        guard chip != nil else { return }
        chip = nil
        selectedID = nil
        expandedFolds = []
        searchDidChange(chipChanged: true)
        requestFocus()
    }

    func requestFocus() { focusRequest += 1 }

    /// A suggestion chip under an empty query: searches with its words.
    func runSuggestion(_ text: String) {
        query = text
        requestFocus()
    }

    // MARK: Detail

    /// Reads the selected clip's full text and the text in its picture for the preview pane. A newer selection
    /// cancels the read.
    func loadSelectedDetail() {
        detailTask?.cancel()
        guard let clip = selectedItem?.clip else {
            selectedDetail = nil
            return
        }
        if selectedDetail?.id != clip.id { selectedDetail = previewDetails[clip.id] }
        guard previewDetails[clip.id] == nil else { return }
        let clipboard = clipboard
        detailTask = Task { [weak self] in
            let detail = await clipboard.detail(clip.id)
            guard !Task.isCancelled, let self, selectedItem?.clip?.id == clip.id else { return }
            selectedDetail = detail
        }
    }

    // MARK: Lifecycle

    /// The panel is about to show: starts from an empty query, remembers which clips were there, and reads results.
    func panelWillOpen(frontAppName: String?) {
        self.frontAppName = frontAppName
        knownRecentIDs = Set(clipboard.recent.map(\.id))
        freshClipIDs = []
        phase = .entering
        selectedID = nil
        requestFocus()
    }

    /// The panel closed: everything it searched or showed goes, and the clips' vectors are released.
    func panelDidClose() {
        answers.panelDidClose()
        clipTask?.cancel()
        clipTask = nil
        toastTask?.cancel()
        toastTask = nil
        detailTask?.cancel()
        detailTask = nil
        toast = nil
        showsOptInSheet = false
        chip = nil
        searchedChip = nil
        scope = .all
        expandedFolds = []
        selectedDetail = nil
        if query.isEmpty { searchDidChange(chipChanged: true) } else { query = "" }
        nameSearch.stop()
        meaningSearch.stop()
        similarSearch.clear()
        clipboard.releaseMemory()
    }

    /// Clips changed while the panel is open (a copy, a pin, a delete, a vector stored): new recent clips are marked
    /// fresh so they slide in, an answer reading or citing a clip that's gone is dropped, and a clip search runs
    /// again.
    func clipsDidChange() {
        answers.clipsDidChange()
        let recent = Set(clipboard.recent.map(\.id))
        freshClipIDs.formUnion(recent.subtracting(knownRecentIDs))
        knownRecentIDs = recent
        if !isEmptyQuery { runClipSearch(debounce: .zero) }
    }

    func resultsDidChange() {
        resultsRevision += 1
        answers.resultsDidChange()
    }

    // MARK: Toast

    func showToast(_ message: String, undo: ClipID? = nil) {
        let toast = LookoutPanelToast(message: message, undo: undo)
        self.toast = toast
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: toast.duration)
            guard !Task.isCancelled, let self, self.toast?.id == toast.id else { return }
            self.toast = nil
        }
    }

    func dismissToast() {
        toastTask?.cancel()
        toastTask = nil
        toast = nil
    }

    isolated deinit {
        clipTask?.cancel()
        toastTask?.cancel()
        detailTask?.cancel()
    }
}
