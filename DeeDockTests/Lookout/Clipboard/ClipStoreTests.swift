import Foundation
import Testing
@testable import DeeDock

/// The clip store's retention and lifecycle: what expires, what a repeated copy does, and that turning Clipboard off
/// leaves nothing behind.
struct ClipStoreTests {
    private func text(_ text: String) -> NewClip {
        NewClip(kind: .text, hash: ClipHash.text(text, kind: .text), text: text, length: text.utf16.count,
                isTruncated: false, source: ClipboardSource(bundleID: "com.apple.Notes", name: "Notes"), picture: nil)
    }

    @Test("Retention removes old clips but never pinned ones, and a repeated copy moves its clip to the top")
    func retention() async throws {
        let folder = LookoutTestFolder()
        let store = ClipStore(folder: folder.url.appending(path: "Clipboard", directoryHint: .isDirectory))
        try await store.open()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let fortyDaysAgo = now.addingTimeInterval(-40 * 86_400)

        let old = try await store.add(text("Gate code for the bike shed is on the blue note"), now: fortyDaysAgo).id
        let pinned = try await store.add(text("Lentil soup: two carrots, one onion"), now: fortyDaysAgo).id
        try await store.setPinned(pinned, true)
        let fresh = try await store.add(text("Tram leaves at 7:42 from platform 3"), now: now).id

        let cutoff = try #require(ClipboardSettings.Retention.thirtyDays.cutoff(now: now))
        #expect(try await store.removeExpired(before: cutoff) == 1)
        #expect(try await store.recent(limit: 10).map(\.id) == [fresh, pinned])
        #expect(try await store.detail(old) == nil)

        // The same text copied again: no second clip, the first one moves up.
        let again = try await store.add(text("Lentil soup: two carrots, one onion"), now: now.addingTimeInterval(60))
        #expect(again == .movedToTop(pinned))
        #expect(try await store.recent(limit: 10).map(\.id) == [pinned, fresh])

        // Words find it while it's typed (prefix), and a deleted clip disappears until it's restored.
        #expect(try await store.search(ClipSearchRequest(text: "platfo")).hits.map(\.id) == [fresh])
        try await store.markDeleted(fresh, now: now)
        #expect(try await store.search(ClipSearchRequest(text: "platform")).hits.isEmpty)
        try await store.restore(fresh)
        #expect(try await store.search(ClipSearchRequest(text: "platform")).hits.map(\.id) == [fresh])
    }

    @Test("Wiping deletes the folder and leaves the store closed")
    func wipe() async throws {
        let folder = LookoutTestFolder()
        let store = ClipStore(folder: folder.url.appending(path: "Clipboard", directoryHint: .isDirectory))
        try await store.open()
        _ = try await store.add(text("Something to forget"), now: Date())

        try await store.wipe()

        #expect(!FileManager.default.fileExists(atPath: store.folder.path))
        await #expect(throws: ClipStore.Failure.closed) { try await store.recent(limit: 1) }
    }
}
