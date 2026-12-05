import AppKit
import os

extension LookoutClipboard {
    /// The pasteboard changed while capture runs. Everything that decides whether to read happens here, on the main
    /// actor, at the moment the change is noticed: the app it belongs to (`ClipboardWatcher` credits it to the app in
    /// front when it was made, or reports it `.unclear`), the advertised types, the access macOS grants. Only then is
    /// one representation read (`ClipboardReader`), and the rest of the work goes on in `captureTask`.
    func pasteboardChanged(_ change: ClipboardWatcher.Change) {
        guard isRunning, settings.isCapturing, let pasteboard else { return }
        guard case .copied(let source) = change else {
            // Which app copied can't be told, so the exclude list can't be applied: skipped unread.
            skipped.unclearSource += 1
            return
        }
        let types = (pasteboard.types ?? []).map(\.rawValue)
        switch ClipboardCaptureRules.decide(types: types, source: source, settings: settings) {
        case .markedPrivate:
            skipped.markedPrivate += 1
            return
        case .excludedApp, .empty:
            return
        case .read:
            break
        }
        // Checked per copy: the person can change it in System Settings at any time. Reading while macOS would ask
        // would put its prompt up for every copy, so Clipboard waits until it's allowed (Settings says so).
        access = ClipboardPasteboardAccess(pasteboard)
        guard access == .allowed, let payload = ClipboardReader.read(from: pasteboard) else { return }
        if case .text(let text, _) = payload, ClipboardSecretDetector.containsSecret(text) {
            skipped.secrets += 1
            return
        }
        keepInOrder(payload, source: source, at: now())
    }

    /// Keeps `payload` after every copy noticed before it, so a picture that takes a moment to prepare never lands
    /// above a text copied after it.
    private func keepInOrder(_ payload: ClipboardPayload, source: ClipboardSource, at date: Date) {
        let previous = captureTask
        keepingCount += 1
        captureTask = Task(priority: .utility) { [weak self] in
            // Every copy counts itself out, kept or not, so `isKeeping` ends with the last one.
            defer { self?.keepingCount = max(0, (self?.keepingCount ?? 1) - 1) }
            await previous?.value
            guard !Task.isCancelled, let self else { return }
            do {
                try await keep(payload, source: source, at: date)
            } catch is CancellationError {
                return
            } catch ClipStore.Failure.closed {
                return
            } catch {
                // Never the content: only what went wrong.
                LookoutLog.logger.error("Clipboard couldn't keep a copy: \(String(describing: error), privacy: .public)")
                return
            }
            guard !Task.isCancelled else { return }
            clipsChanged()
            processor.schedule()
        }
    }

    /// Turns a payload into a clip: a new one, or the clip with the same content moved to the top.
    ///
    /// - Throws: `ClipPicture.Failure`, `ClipStore.Failure`, SQLite or file errors, or `CancellationError`.
    private func keep(_ payload: ClipboardPayload, source: ClipboardSource, at date: Date) async throws {
        let clip: NewClip
        switch payload {
        case .text(let text, let length):
            clip = NewClip(kind: .text, hash: ClipHash.text(text, kind: .text), text: text, length: length,
                           isTruncated: length > text.utf16.count, source: source, picture: nil)
        case .fileNames(let names):
            let text = names.joined(separator: "\n")
            clip = NewClip(kind: .files, hash: ClipHash.text(text, kind: .files), text: text, length: names.count,
                           isTruncated: false, source: source, picture: nil)
        case .picture(let data):
            // The same picture copied again moves its clip up without being decoded.
            let hash = try await ClipPicture.hash(of: data)
            if try await store.moveToTop(hash: hash, source: source, now: date) != nil { return }
            let picture = try await ClipPicture.make(from: data)
            try Task.checkCancellation()
            clip = NewClip(kind: .picture, hash: picture.hash, text: "", length: 0, isTruncated: false,
                           source: source, picture: picture)
        }
        try Task.checkCancellation()
        _ = try await store.add(clip, now: date)
    }
}
