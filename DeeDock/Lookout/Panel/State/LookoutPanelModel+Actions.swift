import AppKit

/// What the panel does with a row, the keyboard's commands, the opt-in sheet, and pause. Every action on a row reports
/// `lookout_panel_action` with the row's section and rank; never its content.
extension LookoutPanelModel {
    // MARK: Keys

    /// What the key monitor needs to route a key (`LookoutPanelKeyRouter`).
    func keyContext(fieldHasSelection: Bool, fieldIsComposing: Bool = false) -> LookoutPanelKeyRouter.Context {
        let selection: LookoutPanelKeyRouter.Selection? = switch selectedItem {
        case .clip(let clip, _)?: .clip(isPicture: clip.kind == .picture)
        case .name?, .lookout?: .file
        case nil: nil
        }
        return LookoutPanelKeyRouter.Context(sheetShown: showsOptInSheet, hasChip: chip != nil,
                                             fieldIsEmpty: query.isEmpty, fieldHasSelection: fieldHasSelection,
                                             fieldIsComposing: fieldIsComposing,
                                             selection: selection)
    }

    /// Runs a key command. Returns false when it did nothing, so the key can beep or go on.
    @discardableResult
    func perform(_ command: LookoutPanelCommand) -> Bool {
        switch command {
        case .moveSelection(let delta): moveSelection(by: delta)
        case .primary: guard let item = selectedItem else { return false }; runPrimary(item)
        case .searchWith: guard let item = selectedItem else { return false }; searchWith(item)
        case .pasteAnswer: return pasteAnswer?() ?? false
        case .copy: guard let item = selectedItem else { return false }; copy(item)
        case .togglePin: guard let clip = selectedItem?.clip else { return false }; togglePin(clip)
        case .savePicture: guard let clip = selectedItem?.clip else { return false }; savePicture(clip)
        case .reveal: guard let item = selectedItem else { return false }; reveal(item)
        case .delete: guard let clip = selectedItem?.clip else { return false }; delete(clip)
        case .removeChip: removeChip()
        case .cycleScope(let backwards): setScope(scope.next(clipboardOn: clipboardState.isOn, backwards: backwards))
        case .escape:
            if chip != nil { removeChip() } else { host?.closePanel() }
        case .confirmSheet: turnOnClipboard()
        case .dismissSheet: showsOptInSheet = false
        }
        return true
    }

    // MARK: Rows

    /// ↩ and a double-click: paste a clip, open a file.
    func runPrimary(_ item: LookoutPanelItem) {
        if let clip = item.clip { paste(clip) } else { open(item) }
    }

    /// Writes the clip to the pasteboard, closes the panel and pastes it in the app in front. Without Accessibility
    /// DOKK can't send ⌘V, so the clip stays copied and the toast says how to paste it.
    ///
    /// The paste is bound to the panel session it started in (taken before the write, which can take a moment) and to
    /// DOKK's write: the host sends ⌘V only if both still hold (`LookoutPanelHost.closeAndPaste`).
    func paste(_ clip: ClipSummary) {
        let position = analyticsPosition(of: .clip(clip.id))
        let session = host?.session
        let stillWanted = writeGuard()
        Task {
            guard let changeCount = await clipboard.writeToPasteboard(clip.id, if: stillWanted) else {
                // Abandoned on purpose (panel gone, something newer copied): nothing to say.
                if stillWanted() { showToast(String(localized: .lookoutPanelToastCopyFailed)) }
                return
            }
            if let session, host?.canPaste == true {
                track(.paste, position)
                host?.closeAndPaste(session: session, changeCount: changeCount)
            } else {
                track(.pasteCopied, position)
                showToast(String(localized: .lookoutPanelToastPasteNeedsAccess))
            }
        }
    }

    /// ⌘C: a clip goes back to the pasteboard; a file is copied as a file, as Finder copies it.
    func copy(_ item: LookoutPanelItem) {
        let position = analyticsPosition(of: item.id)
        if let clip = item.clip {
            let stillWanted = writeGuard()
            Task {
                guard await clipboard.writeToPasteboard(clip.id, if: stillWanted) != nil else {
                    if stillWanted() { showToast(String(localized: .lookoutPanelToastCopyFailed)) }
                    return
                }
                track(.copy, position)
                showToast(String(localized: clip.kind == .picture ? .lookoutPanelToastPictureCopied
                                                                  : .lookoutPanelToastCopied))
            }
        } else if let file = item.fileItem {
            guard clipboard.writeToPasteboard(objects: [file.url as NSURL]) != nil else { return }
            track(.copy, position)
            showToast(String(localized: .lookoutPanelToastFileCopied))
        }
    }

    /// Whether a clip write started now should still happen once the clip is read: the panel is still open in this
    /// session and nothing changed the pasteboard meanwhile. Reading a clip takes an await; if the person dismissed
    /// the panel and copied something else in the meantime, writing would replace their newer copy.
    private func writeGuard() -> () -> Bool {
        let session = host?.session
        let changeCount = clipboard.pasteboard?.changeCount
        return { [weak self] in
            guard let self, let session, host?.isOpen(in: session) == true else { return false }
            return clipboard.pasteboard?.changeCount == changeCount
        }
    }

    /// ⌘↩: searches with the row: "Search with This" for a clip, "Find Similar" for a file.
    func searchWith(_ item: LookoutPanelItem) {
        let position = analyticsPosition(of: item.id)
        switch item {
        case .clip(let clip, _):
            track(.searchWith, position)
            setChip(.clip(clip))
        case .name(let file):
            track(.findSimilar, position)
            setChip(.file(file, segmentID: nil, isPicture: LookoutPictureDrop.isPictureFile(file.url)))
        case .lookout(let hit):
            track(.findSimilar, position)
            setChip(.file(hit.fileItem, segmentID: hit.segmentID, isPicture: hit.kind == .image || hit.kind == .screenshot))
        }
    }

    func togglePin(_ clip: ClipSummary) {
        let pinned = !clip.isPinned
        track(pinned ? .pin : .unpin, analyticsPosition(of: .clip(clip.id)))
        Task {
            await clipboard.setPinned(clip.id, pinned)
            showToast(String(localized: pinned ? .lookoutPanelToastPinned : .lookoutPanelToastUnpinned))
        }
    }

    /// ⌘⌫: the clip disappears at once and the toast offers Undo for `ClipboardLimits.undoWindow`. The selection
    /// moves to the row below, or above at the end.
    func delete(_ clip: ClipSummary) {
        track(.delete, analyticsPosition(of: .clip(clip.id)))
        let rows = rows
        if let index = rows.firstIndex(where: { $0.id == .clip(clip.id) }) {
            let next = index + 1 < rows.count ? rows[index + 1] : index > 0 ? rows[index - 1] : nil
            selectedID = next?.id
        }
        // Gone from the list now, before the store answers; the next search or refresh agrees. An answer that read or
        // cites it goes too, so it can't be copied or pasted.
        clipResults.hits.removeAll { $0.id == clip.id }
        answers.clipRemoved(clip.id)
        Task {
            await clipboard.delete(clip.id)
            showToast(String(localized: .lookoutPanelToastDeleted), undo: clip.id)
        }
    }

    /// The toast's Undo.
    func undoDelete(_ id: ClipID) {
        track(.undoDelete, nil)
        dismissToast()
        Task {
            await clipboard.undoDelete(id)
            runClipSearch(debounce: .zero)
        }
    }

    /// ⌘S: the picture goes to Downloads as a PNG.
    func savePicture(_ clip: ClipSummary) {
        guard clip.kind == .picture, let url = clip.pictureURL else { return }
        track(.savePicture, analyticsPosition(of: .clip(clip.id)))
        let copiedAt = clip.copiedAt
        Task {
            let saved = await LookoutPanelPictureSaver.saveToDownloads(url, copiedAt: copiedAt)
            showToast(String(localized: saved != nil ? .lookoutPanelToastSaved : .lookoutPanelToastSaveFailed))
        }
    }

    /// ↩ on a file: opens it in its app and closes the panel.
    func open(_ item: LookoutPanelItem) {
        guard let file = item.fileItem else { return }
        track(.open, analyticsPosition(of: item.id))
        host?.closePanel()
        // Asynchronous: `NSWorkspace.open(_:)` waits for Launch Services on the main thread (about a quarter second
        // in a recording), which stalls the panel's close animation.
        NSWorkspace.shared.open(file.url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
    }

    /// ⌘R on a file: shows it in Finder and closes the panel.
    func reveal(_ item: LookoutPanelItem) {
        guard let file = item.fileItem else { return }
        track(.reveal, analyticsPosition(of: item.id))
        host?.closePanel()
        HubFileOperations.revealInFinder([file.url])
    }

    // MARK: Clipboard

    /// "Turn On" in the opt-in sheet: the choices made in the sheet are already saved; this switches Clipboard on.
    func turnOnClipboard() {
        guard showsOptInSheet else { return }
        showsOptInSheet = false
        track(.turnOnClipboard, nil)
        Task {
            await clipboard.setEnabled(true)
            showToast(String(localized: .lookoutPanelToastOn))
        }
    }

    /// "Pause" and "Resume" beside the lock line.
    func togglePause() {
        let paused = !clipboard.settings.isPaused
        clipboard.setPaused(paused)
        track(paused ? .pause : .resume, nil)
        showToast(String(localized: paused ? .lookoutPanelToastPaused : .lookoutPanelToastResumed))
    }

    /// "Add App…" in the opt-in sheet. The app picker takes the keyboard, so the panel stays open meanwhile.
    func addExcludedApp() {
        host?.holdOpen(true)
        Task {
            let url = await appPicker.chooseApp()
            host?.holdOpen(false)
            if let url { clipboard.addExcludedApp(at: url) }
            requestFocus()
        }
    }

    // MARK: Analytics

    /// The section a row is in and its 1-based rank there, for `lookout_panel_action`.
    func analyticsPosition(of id: LookoutPanelItemID) -> (AnalyticsLookoutPanelSection, Int)? {
        guard let position = content.position(of: id) else { return nil }
        let section: AnalyticsLookoutPanelSection = switch position.section {
        case .recent: .recent
        case .clipboard: position.isWeak ? .clipboardWeak : .clipboard
        case .names: .names
        case .meaning: position.isWeak ? .meaningWeak : .meaning
        }
        return (section, position.rank)
    }

    func track(_ action: AnalyticsLookoutPanelAction, _ position: (AnalyticsLookoutPanelSection, Int)?) {
        Analytics.track(.lookoutPanelAction(action, section: position?.0, rank: position?.1))
    }
}
