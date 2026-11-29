import Foundation

/// What Flix Pick learned on this Mac, in `memory.json` in Flix's Application Support folder.
///
/// **Picks**: what was picked in other apps' Open and Save pickers, by app and path
/// (``FlixPickMemory``). Flix Pick ranks a file picked in that app before.
///
/// **Drops**: Flix Files' panel counted the kinds of files dropped on each app ("pdf", "image").
/// Nothing adds to those counts any more; Flix Pick still reads them (``dropCounts(for:)``) until
/// **Forget**. The opens and tips Flix Files kept for its sidebar stay in the file, unread.
///
/// Everything is counts; **Forget** empties it. Only runs while `learnsDragDestinations` is on:
/// `FlixIntelligence` asks nothing otherwise, and each method checks it too. Main actor.
@MainActor
final class FlixDragMemoryProvider: FlixDragMemoryProviding {
    private let services: FlixSmartServices
    private(set) var memory = FlixDragMemory()
    private let file: FlixJSONFile<FlixDragMemory>?

    init(services: FlixSmartServices) {
        self.services = services
        file = services.storage.map { FlixJSONFile(url: $0.appending(path: "memory.json"), delay: .seconds(2)) }
        do { memory = try file?.load() ?? FlixDragMemory() } catch { file?.quarantine() }
    }

    func stop() { file?.flush() }

    func forget() {
        memory = FlixDragMemory()
        save()
    }

    // MARK: Flix Pick

    func pickerPicks(for app: String) -> [String: FlixPickMemory.Entry] {
        guard services.settings.learnsDragDestinations else { return [:] }
        return memory.picks?.picks(for: app) ?? [:]
    }

    func recordPickerPick(_ path: String, isFolder: Bool, app: String) {
        guard services.settings.learnsDragDestinations else { return }
        var picks = memory.picks ?? FlixPickMemory()
        picks.record(path, isFolder: isFolder, app: app, at: .now)
        memory.picks = picks
        save()
    }

    func forgetPickerPick(_ path: String, app: String) {
        guard memory.picks?.picks(for: app)[FlixPaths.standardized(path)] != nil else { return }
        memory.picks?.forget(path, app: app)
        save()
    }

    func dropCounts(for destination: String) -> [String: Int] {
        guard services.settings.learnsDragDestinations else { return [:] }
        return memory.drops.compactMapValues { $0[destination] }
    }

    private func save() { file?.schedule(memory) }

    /// The plural name of a drag memory kind (``FlixDragMemory/kindClass(of:)``): "PDFs", "pictures".
    static func kindName(_ kind: String) -> String {
        switch kind {
        case "pdf": String(localized: .flixDragKindPDFs)
        case "image": String(localized: .flixDragKindPictures)
        case "spreadsheet": String(localized: .flixDragKindSpreadsheets)
        case "presentation": String(localized: .flixDragKindPresentations)
        case "document": String(localized: .flixDragKindDocuments)
        case "archive": String(localized: .flixDragKindArchives)
        case "folder": String(localized: .flixDragKindFolders)
        case "app": String(localized: .flixDragKindApps)
        case "link": String(localized: .flixDragKindLinks)
        default: String(localized: .flixDragKindFiles)
        }
    }
}
