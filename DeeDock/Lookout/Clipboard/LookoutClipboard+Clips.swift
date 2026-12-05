import AppKit
import os

/// What the panel does with clips: search them, read one, pin, delete with Undo, and copy one back.
extension LookoutClipboard {
    // MARK: Search

    /// Searches the clips. Empty results while Clipboard is off or its store is closed.
    func search(_ request: ClipSearchRequest) async -> ClipSearchResults {
        guard isRunning else { return .empty }
        do {
            return try await store.search(request)
        } catch {
            if !(error is ClipStore.Failure) {
                LookoutLog.logger.error("Clip search failed: \(String(describing: error), privacy: .public)")
            }
            return .empty
        }
    }

    /// Searches the clips for typed words, by meaning too when the query encoder can embed them (it caches recent
    /// queries, so the panel's file search asking for the same vector costs nothing more).
    ///
    /// The encoder's cold start can take about 0.4 s; a caller that wants words-first results right away runs
    /// `search(_:)` without a vector first.
    func search(text: String, kinds: Set<ClipKind>? = nil, prefixLast: Bool = true) async -> ClipSearchResults {
        let vector = await queryVector(for: text)
        guard !Task.isCancelled else { return .empty }
        return await search(ClipSearchRequest(text: text, vector: vector, kinds: kinds, prefixLast: prefixLast))
    }

    /// The typed query's meaning vector (`Prompts.query`), or nil when there's no encoder, no text, or it failed.
    func queryVector(for text: String) async -> [Float]? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let encoder = encoder() else { return nil }
        return try? await encoder.embed(query: trimmed)
    }

    /// A clip with its full text and the text read in it; nil when it's gone.
    func detail(_ id: ClipID) async -> ClipDetail? {
        guard isRunning else { return nil }
        return try? await store.detail(id)
    }

    /// A clip's stored meaning vector, for "Search with this"; nil while it has none.
    func storedVector(_ id: ClipID) async -> [Float]? {
        guard isRunning else { return nil }
        return try? await store.storedVector(id)
    }

    // MARK: Changing

    /// Pins or unpins a clip. Pinned clips never expire.
    func setPinned(_ id: ClipID, _ pinned: Bool) async {
        guard isRunning else { return }
        do {
            try await store.setPinned(id, pinned)
            clipsChanged()
        } catch {
            LookoutLog.logger.error("Can't pin a clip: \(String(describing: error), privacy: .public)")
        }
    }

    /// Deletes a clip so it disappears at once, and removes it for good `ClipboardLimits.undoWindow` later unless
    /// `undoDelete` brings it back first. A quit within the window removes it at the next start.
    func delete(_ id: ClipID) async {
        guard isRunning else { return }
        do {
            try await store.markDeleted(id, now: now())
        } catch {
            LookoutLog.logger.error("Can't delete a clip: \(String(describing: error), privacy: .public)")
            return
        }
        clipsChanged()
        purgeTasks[id]?.cancel()
        let store = store
        purgeTasks[id] = Task(priority: .utility) { [weak self] in
            try? await Task.sleep(for: ClipboardLimits.undoWindow)
            guard !Task.isCancelled else { return }
            try? await store.purgeDeleted(id)
            self?.purgeTasks[id] = nil
            self?.clipsChanged()
        }
    }

    /// Brings back a clip deleted within the undo window.
    func undoDelete(_ id: ClipID) async {
        guard isRunning else { return }
        purgeTasks[id]?.cancel()
        purgeTasks[id] = nil
        do {
            try await store.restore(id)
            clipsChanged()
        } catch {
            LookoutLog.logger.error("Can't restore a clip: \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: Pasteboard

    /// Writes a clip back to the pasteboard (Copy, and the first step of Paste) and moves it to the top. DOKK's own
    /// write is acknowledged, so it isn't kept again as a new copy.
    ///
    /// A picture goes out as PNG and TIFF, so apps that read only one of them can paste it; text and file names as
    /// plain text.
    ///
    /// - Returns: False when the clip is gone or its picture can't be read.
    @discardableResult
    func writeToPasteboard(_ id: ClipID) async -> Bool {
        guard let pasteboard, let detail = await detail(id) else { return false }
        let item = NSPasteboardItem()
        switch detail.summary.kind {
        case .text, .files:
            item.setString(detail.text, forType: .string)
        case .picture:
            guard let url = detail.summary.pictureURL, let png = try? Data(contentsOf: url) else { return false }
            item.setData(png, forType: .png)
            if let tiff = NSImage(data: png)?.tiffRepresentation { item.setData(tiff, forType: .tiff) }
        }
        pasteboard.clearContents()
        guard pasteboard.writeObjects([item]) else { return false }
        watcher?.acknowledgeCurrentChange()
        try? await store.moveToTop(id, now: now())
        clipsChanged()
        return true
    }

    /// Writes something that isn't a clip to the pasteboard (a file's Copy, an answer from the panel) and acknowledges
    /// the write, so Clipboard doesn't keep DOKK's own copy as a new clip. Works whether or not Clipboard is on.
    ///
    /// - Returns: False when the pasteboard refused the objects, or there's no pasteboard (previews).
    @discardableResult
    func writeToPasteboard(objects: [any NSPasteboardWriting]) -> Bool {
        guard let pasteboard, !objects.isEmpty else { return false }
        pasteboard.clearContents()
        guard pasteboard.writeObjects(objects) else { return false }
        watcher?.acknowledgeCurrentChange()
        return true
    }
}
