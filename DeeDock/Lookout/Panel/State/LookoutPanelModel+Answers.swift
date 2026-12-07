import AppKit

/// What the answer card (`LookoutPanelAnswers`, DEE-174) uses: the question, the strong results it may read, selecting a
/// source's row, and putting an answer into the app in front. `LookoutPanelAnswerSlot` shows the card above the
/// results.
extension LookoutPanelModel {
    /// The typed question, trimmed; nil while a chip searches or nothing is typed. Answers never run for a chip.
    var answerQuery: String? {
        guard chip == nil else { return nil }
        let text = trimmedQuery
        return text.isEmpty ? nil : text
    }

    /// The strong results in list order (Clipboard, names, by meaning), at most `limit`, with the text each holds.
    /// Clips are read in full from the store. A Lookout hit gives the passage it was found in, read from the index,
    /// with its snippet as the place to cut around; the snippet alone (or the stored excerpt) when the passage can't
    /// be read. A one-line snippet often leaves out the answer: asked "welche Frist?", the line around "Frist" may
    /// not hold the date. Rows without text are left out. The scope filter applies, as the list shows it.
    func answerSources(limit: Int) async -> [LookoutPanelAnswerSource] {
        let strong = content.sections.flatMap(\.strong)
        var segments: [Int64: String] = [:]
        for case .lookout(let hit) in strong.prefix(limit * 2) {
            if let id = hit.segmentID { segments[id] = hit.path }
        }
        let passages = await engine.passageTexts(segments: segments)
        var sources: [LookoutPanelAnswerSource] = []
        for item in strong {
            guard sources.count < limit, !Task.isCancelled else { break }
            switch item {
            case .clip(let clip, _):
                var detail = previewDetails[clip.id]
                if detail == nil { detail = await clipboard.detail(clip.id) }
                // Gone meanwhile (deleted, expired, wiped): never read.
                guard let detail else { continue }
                let text = clip.kind == .picture ? detail.ocrText ?? "" : detail.text
                guard !text.isEmpty else { continue }
                sources.append(LookoutPanelAnswerSource(
                    id: item.id, kind: .clip(clip.kind), title: LookoutPanelClipText.title(clip),
                    appName: clip.source.name, text: text))
            case .name(let file):
                // A name says nothing about what's inside; the name itself is the text.
                sources.append(LookoutPanelAnswerSource(id: item.id, kind: .file, title: file.name, appName: nil,
                                                        text: file.name))
            case .lookout(let hit):
                let snippet = hit.snippet.map { LookoutSnippet(marked: $0).text } ?? hit.excerpt
                var passage = hit.segmentID.flatMap { passages[$0] }
                // Read again since the search, the segment's ID may now hold another page of the same file.
                if let found = passage, let snippet, !LookoutAnswerPrompt.holds(found, focus: snippet) { passage = nil }
                let text = passage ?? snippet ?? ""
                guard !text.isEmpty else { continue }
                sources.append(LookoutPanelAnswerSource(id: item.id, kind: .file, title: hit.fileItem.name,
                                                        appName: nil, text: text,
                                                        focus: passage == nil ? nil : snippet))
            }
        }
        return sources
    }

    /// Selects a source's row (a source chip was clicked): opens its section's fold when it's among the weaker ones,
    /// and goes back to All when the scope hides it.
    func select(_ id: LookoutPanelItemID) {
        if content.position(of: id) == nil, scope != .all { scope = .all }
        if let position = content.position(of: id), position.isWeak { expandedFolds.insert(position.section) }
        guard rows.contains(where: { $0.id == id }) else { return }
        selectedID = id
    }

    /// Copies `text` (the answer's Copy), without Clipboard keeping DOKK's own copy.
    ///
    /// - Returns: The pasteboard's change count after the write; nil when it failed.
    @discardableResult
    func copyText(_ text: String) -> Int? {
        clipboard.writeToPasteboard(objects: [text as NSString])
    }

    /// Pastes `text` in the app in front (⌥↩ on the answer): writes it, closes the panel and sends ⌘V, bound to this
    /// panel session and this write like a clip's paste. Without Accessibility the text stays copied and the toast
    /// says how to paste it. Unlike a clip, the text is at hand: it's written in the same turn as the key or click,
    /// with no await in between, so it can't land after the panel was dismissed or over a newer copy.
    func pasteText(_ text: String) {
        let session = host?.session
        guard let changeCount = copyText(text) else { return }
        if let session, host?.canPaste == true {
            host?.closeAndPaste(session: session, changeCount: changeCount)
        } else {
            showToast(String(localized: .lookoutPanelToastPasteNeedsAccess))
        }
    }
}
