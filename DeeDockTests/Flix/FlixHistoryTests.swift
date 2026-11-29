import Foundation
import Testing
@testable import DeeDock

/// The history's merge rules: one item per path, newest first, removals that stick, a cap that
/// spares flagged items, and persistence that survives a round trip. Flags and removals were Flix
/// Files' doing; histories it saved still carry them.
struct FlixHistoryTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func event(_ path: String, _ activity: FlixActivity = .opened, at offset: TimeInterval,
                       kind: FlixItemKind = .document) -> FlixActivityEvent {
        FlixActivityEvent(path: path, name: (path as NSString).lastPathComponent, kind: kind, activity: activity,
                          date: t0.addingTimeInterval(offset))
    }

    @Test func newerEventsMoveAnItemUpAndKeepItsIdentity() {
        var document = FlixHistoryDocument()
        document.record(event("/a/report.pdf", .downloaded, at: 0))
        document.record(event("/a/notes.txt", at: 10))
        let id = document.items.last!.id
        document.items[1].isFlagged = true
        document.record(event("/a/report.pdf", .opened, at: 20))
        #expect(document.items.map(\.path) == ["/a/report.pdf", "/a/notes.txt"])
        #expect(document.items[0].id == id)
        #expect(document.items[0].activity == .opened)
        #expect(document.items[0].isFlagged)
        #expect(document.items[0].firstSeen == t0)
    }

    @Test func olderEventsOnlyFillInDetails() {
        var document = FlixHistoryDocument()
        document.record(event("/a/report.pdf", .opened, at: 50))
        document.record(FlixActivityEvent(path: "/a/report.pdf", name: "report.pdf", kind: .document, activity: .downloaded,
                                          date: t0.addingTimeInterval(10), contentTypeIdentifier: "com.adobe.pdf"))
        #expect(document.items.count == 1)
        #expect(document.items[0].activity == .opened)
        #expect(document.items[0].date == t0.addingTimeInterval(50))
        #expect(document.items[0].contentTypeIdentifier == "com.adobe.pdf")
    }

    @Test func aDownloadWinsATieWithNew() {
        var document = FlixHistoryDocument()
        document.record(event("/d/file.zip", .created, at: 5))
        document.record(event("/d/file.zip", .downloaded, at: 5))
        #expect(document.items[0].activity == .downloaded)
    }

    @Test func pathsAreStandardizedSoDuplicatesMerge() {
        var document = FlixHistoryDocument()
        document.record(event("/a/b/../report.pdf", at: 0))
        document.record(event("/a/report.pdf", at: 1))
        #expect(document.items.count == 1)
        #expect(document.items[0].path == "/a/report.pdf")
    }

    @Test func removedItemsReturnOnlyWithNewerActivity() {
        var document = FlixHistoryDocument()
        document.record(event("/a/report.pdf", at: 0))
        let key = document.items[0].key
        document.items = []
        document.removed[key] = t0.addingTimeInterval(100)
        #expect(document.items.isEmpty)
        let stale = document.record(event("/a/report.pdf", at: 50))
        #expect(!stale)
        #expect(document.items.isEmpty)
        let fresh = document.record(event("/a/report.pdf", at: 150))
        #expect(fresh)
        #expect(document.items.count == 1)
        #expect(document.removed.isEmpty)
    }

    @Test func theCapDropsTheOldestButNeverFlaggedItems() {
        var document = FlixHistoryDocument()
        document.record(event("/old/flagged.pdf", at: -1))
        document.items[0].isFlagged = true
        // Filled in one batch: one by one, 5,000 events take minutes in a debug build. The last few
        // arrive singly, so the single-event path enforces the cap too.
        let capacity = FlixHistoryDocument.capacity
        document.record(batch: (0..<capacity).map { event("/many/\($0).pdf", at: TimeInterval($0)) })
        for index in capacity..<(capacity + 5) {
            document.record(event("/many/\(index).pdf", at: TimeInterval(index)))
        }
        #expect(document.items.count == FlixHistoryDocument.capacity)
        #expect(document.items.contains { $0.path == "/old/flagged.pdf" })
        #expect(!document.items.contains { $0.path == "/many/0.pdf" })
        #expect(document.items.first?.path == "/many/\(FlixHistoryDocument.capacity + 4).pdf")
    }

    @Test func noiseHasItsOwnSmallerCap() {
        var document = FlixHistoryDocument()
        for index in 0..<(FlixHistoryDocument.noiseCapacity + 10) {
            document.record(event("/p/DerivedData/x/\(index).o", .saved, at: TimeInterval(index)))
        }
        document.record(event("/a/real.pdf", at: -10))
        #expect(document.items.count == FlixHistoryDocument.noiseCapacity + 1)
        #expect(document.items.contains { $0.path == "/a/real.pdf" })
    }

    @Test func aFinishedDownloadReplacesItsPartialEntry() {
        var document = FlixHistoryDocument()
        document.record(event("/Downloads/Report.pdf.crdownload", .created, at: 0))
        document.record(event("/Downloads/Report.pdf", .downloaded, at: 5))
        #expect(document.items.map(\.path) == ["/Downloads/Report.pdf"])
    }

    @Test func decodingNormalizesOrderAndDuplicates() throws {
        var document = FlixHistoryDocument()
        let older = FlixItem(path: "/a/x.pdf", name: "x.pdf", kind: .document, activity: .opened, date: t0)
        let newer = FlixItem(path: "/a/y.pdf", name: "y.pdf", kind: .document, activity: .opened, date: t0.addingTimeInterval(9))
        let duplicate = FlixItem(path: "/a/x.pdf", name: "x.pdf", kind: .document, activity: .saved, date: t0.addingTimeInterval(-9))
        document.items = [older, newer, duplicate]
        let data = try JSONEncoder().encode(document)
        let decoded = try JSONDecoder().decode(FlixHistoryDocument.self, from: data)
        #expect(decoded.items.map(\.path) == ["/a/y.pdf", "/a/x.pdf"])
        #expect(decoded.items[1].activity == .opened)
    }

    @Test func aDocumentWithoutKeysDecodesEmpty() throws {
        let decoded = try JSONDecoder().decode(FlixHistoryDocument.self, from: Data("{}".utf8))
        #expect(decoded.items.isEmpty && decoded.removed.isEmpty && decoded.lastSeen == .distantPast)
    }

    @MainActor @Test func theHistoryPersistsAndSurvivesAnUnreadableFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "flix-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = FlixHistory(folder: folder)
        history.record(event("/a/report.pdf", .downloaded, at: 0))
        history.flush()

        let reloaded = FlixHistory(folder: folder)
        reloaded.load()
        #expect(reloaded.items.map(\.path) == ["/a/report.pdf"])
        #expect(!reloaded.recoveredFromUnreadableFile)

        try Data("{ broken".utf8).write(to: folder.appending(path: "history.json"))
        let recovered = FlixHistory(folder: folder)
        recovered.load()
        #expect(recovered.recoveredFromUnreadableFile)
        #expect(recovered.items.isEmpty)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(names.contains { $0.hasPrefix("history.unreadable-") })
    }

    @Test func storageFoldersAreSeparatePerAppIdentity() {
        #expect(FlixStorageLocation.folderName(bundleIdentifier: "de.benjaminkraatz.DeeDock") == "Flix")
        #expect(FlixStorageLocation.folderName(bundleIdentifier: "de.benjaminkraatz.DeeDock.dev") == "Flix-dev")
        #expect(FlixStorageLocation.folderName(bundleIdentifier: "com.example/other") == "Flix-com-example-other")
        let base = URL(fileURLWithPath: "/tmp/support")
        #expect(FlixStorageLocation.folder(bundleIdentifier: "de.benjaminkraatz.DeeDock.dev", applicationSupport: base).path
                == "/tmp/support/DDock/Flix-dev")
    }

    // MARK: Clear History

    @Test func clearedHistoryRejectsEventsFromBeforeTheClear() throws {
        var document = FlixHistoryDocument.cleared(at: t0.addingTimeInterval(100))
        // Spotlight's next gather replays files opened before the clear: they stay gone.
        let old = document.record(event("/a/old.pdf", at: 50))
        let sameMoment = document.record(event("/a/same-moment.pdf", at: 100))
        let new = document.record(event("/a/new.pdf", at: 101))
        #expect(!old && !sameMoment && new)
        #expect(document.items.map(\.name) == ["new.pdf"])
        // The cutoff survives a round trip, unlike tombstones.
        let decoded = try JSONDecoder().decode(FlixHistoryDocument.self, from: JSONEncoder().encode(document))
        #expect(decoded.clearedAt == t0.addingTimeInterval(100))
    }

    @MainActor @Test func clearingTheLiveHistoryKeepsTheCutoff() {
        let history = FlixHistory(folder: nil)
        history.record(event("/a/report.pdf", at: 0))
        history.clear(at: t0.addingTimeInterval(10))
        history.record([event("/a/report.pdf", at: 5), event("/a/notes.txt", at: 20)])
        #expect(history.items.map(\.name) == ["notes.txt"])
    }
}
