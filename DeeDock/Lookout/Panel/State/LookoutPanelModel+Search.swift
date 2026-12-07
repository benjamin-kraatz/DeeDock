import Foundation

/// How the panel searches: every change of the words or the chip starts all searches at once, and each publishes on
/// its own clock, so names and clips never wait for Lookout's meaning.
///
/// - Typed words: Spotlight names, Lookout content (`LookoutSearch`: keywords first, then meaning), and clips (words
///   first, then with the query's vector, which the query encoder caches, so Lookout asking for the same vector costs
///   nothing more).
/// - A clip chip: clips by its stored vector (its words when it has none yet); files by its picture
///   (`LookoutPictureSearch`) or by its text (`LookoutSearch`).
/// - A file chip: files by the file's stored vector (`LookoutPictureSearch` with `.indexed`), clips by the same vector.
///
/// Words typed beside a chip refine both. Scopes filter the results the panel already has; they never search again.
extension LookoutPanelModel {
    /// How much of a text clip "Search with this" searches files with when it reads its words: the start of it, which
    /// is what the clip's own vector was made from too (`ClipboardLimits.embeddedTextCharacters`).
    nonisolated static let chipTextCharacters = 600

    /// The words or the chip changed: the selection and folds reset, and every search starts again.
    func searchDidChange(chipChanged: Bool) {
        selectedID = nil
        expandedFolds = []
        guard !isPreview else { return }
        perf.queryDidChange()
        syncLookoutAvailability()
        let text = trimmedQuery
        switch chip {
        case nil:
            searchedChip = nil
            similarSearch.clear()
            nameSearch.search(text, scope: .thisMac)
            meaningSearch.search(text, scope: .thisMac)
        case .clip(let clip):
            nameSearch.search("", scope: .thisMac)
            // Must match `meaning`, which lists the similar search's results exactly when this starts it.
            if chip?.searchesFilesBySimilarity == true {
                meaningSearch.search("", scope: .thisMac)
                if let url = clip.pictureURL {
                    searchSimilar(.file(url), words: text, chipChanged: chipChanged)
                } else {
                    // A picture clip without its file: nothing to search files with.
                    searchedChip = nil
                    similarSearch.clear()
                }
            } else {
                searchedChip = nil
                similarSearch.clear()
                let words = String(clip.preview.prefix(Self.chipTextCharacters))
                meaningSearch.search(text.isEmpty ? words : words + " " + text, scope: .thisMac)
            }
        case .file(let item, let segmentID, let isPicture):
            nameSearch.search("", scope: .thisMac)
            meaningSearch.search("", scope: .thisMac)
            searchSimilar(.indexed(path: item.url.path, segmentID: segmentID, fallback: isPicture ? item.url : nil),
                          words: text, chipChanged: chipChanged)
        }
        runClipSearch(debounce: Self.clipDebounce)
        queryDidChange?()
    }

    /// Searches files with the chip's picture or stored vector. The same chip with new words only searches again with
    /// the vector it has, never reading the picture again.
    private func searchSimilar(_ input: LookoutPictureInput, words: String, chipChanged: Bool) {
        if !chipChanged, searchedChip == chip {
            similarSearch.updateWords(words)
            return
        }
        searchedChip = chip
        similarSearch.search(input, source: .similar, scope: .thisMac, words: words)
    }

    /// The panel's own searches follow the engine: they run while Lookout runs, with the settings' filter.
    func syncLookoutAvailability() {
        let running = engine.isRunning
        let filter = engine.searchFilter
        meaningSearch.filter = filter
        similarSearch.filter = filter
        if meaningSearch.isAvailable != running { meaningSearch.isAvailable = running }
        if similarSearch.isAvailable != running { similarSearch.isAvailable = running }
    }

    // MARK: Clips

    /// Searches the clips for the current words or chip, after `debounce`. Publishes the search by words at once,
    /// then again with meaning once there's a vector. A newer search cancels this one.
    func runClipSearch(debounce: Duration) {
        clipTask?.cancel()
        clipTask = nil
        let text = trimmedQuery
        let chip = chip
        guard clipboard.settings.isEnabled, chip != nil || !text.isEmpty else {
            if clipResults != .empty { clipResults = .empty }
            return
        }
        let clipboard = clipboard
        let engine = engine
        clipTask = Task { [weak self] in
            if debounce > .zero { try? await Task.sleep(for: debounce) }
            guard !Task.isCancelled else { return }
            switch chip {
            case nil:
                let words = await clipboard.search(ClipSearchRequest(text: text))
                guard !Task.isCancelled else { return }
                self?.publish(words)
                let vector = await clipboard.queryVector(for: text)
                guard !Task.isCancelled, let vector else { return }
                let final = await clipboard.search(ClipSearchRequest(text: text, vector: vector, prefixLast: false))
                guard !Task.isCancelled else { return }
                self?.publish(final)
            case .clip(let clip):
                let vector = await clipboard.storedVector(clip.id)
                guard !Task.isCancelled else { return }
                // Without a vector yet, the clip's own words find its neighbours.
                let words = vector == nil && text.isEmpty ? String(clip.preview.prefix(Self.chipTextCharacters)) : text
                let results = await clipboard.search(ClipSearchRequest(
                    text: words, vector: vector, queryIsPicture: clip.kind == .picture, prefixLast: false,
                    excluding: [clip.id]))
                guard !Task.isCancelled else { return }
                self?.publish(results)
            case .file(let item, _, _):
                let stored = await engine.storedVectors(forPaths: [item.url.path])[item.url.path]
                guard !Task.isCancelled else { return }
                guard stored != nil || !text.isEmpty else {
                    self?.publish(.empty)
                    return
                }
                let results = await clipboard.search(ClipSearchRequest(
                    text: text, vector: stored?.vector, queryIsPicture: stored?.isPicture ?? false, prefixLast: false))
                guard !Task.isCancelled else { return }
                self?.publish(results)
            }
        }
    }

    private func publish(_ results: ClipSearchResults) {
        clipResults = results
        resultsDidChange()
    }
}
