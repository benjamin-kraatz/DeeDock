import Foundation
import UniformTypeIdentifiers

/// Everything the ranking needs about one picker, as values read on the main actor.
struct FlixPickContext {
    /// The app's name as macOS supplies it; never translated.
    var appName: String
    var types: FlixPickDocumentTypes
    /// Flix Files' history, newest first.
    var items: [FlixItem]
    /// What was picked in this app's pickers before, by standardized path.
    var picks: [String: FlixPickMemory.Entry]
    /// Drops on this app by drag memory kind.
    var dropCounts: [String: Int]
    var threads: [FlixThread]
    /// Items the sensitive guard flagged; never suggested.
    var sensitive: Set<FlixItem.ID>
    /// The sensitive guard's cached verdict by standardized path, for paths the history may no
    /// longer list (learned picks). True: flagged, never suggested.
    var isSensitivePath: (String) -> Bool = { _ in false }
    var hidesNoise: Bool
    var home: String = NSHomeDirectory()
    var now: Date
}

/// Flix Pick's suggestions for one picker: the rows the rail shows, and the wider ranking they
/// were cut from, for measuring what the confidence gate held back.
struct FlixPickSuggestions {
    /// The best confident candidates (``FlixPickSignals/isConfident``), highest score first. Empty
    /// when nothing is confident: the rail stays hidden.
    var rows: [FlixPickRow]
    /// The best candidates by score whether confident or not, as standardized paths, highest
    /// first. Never shown; only a chosen file's place in it is reported.
    var ranked: [String]
}

/// Builds Flix Pick's rows from what Flix already knows: its file history, drag memory, its
/// Threads, and what was picked in this app before.
///
/// Rows are files: history rows that fit the app's declared types (``FlixPickDocumentTypes``; no
/// filter when it declares none), plus files picked here before that the history no longer lists.
/// Links, apps, noise, and files the sensitive guard flagged are never suggested; folders only
/// when the app declares it opens folders. Only confident candidates become rows.
///
/// Nothing here touches the disk or another app: existence is checked afterwards, off the main
/// actor and only where the read policy allows (`FlixPickCoordinator`).
enum FlixPickCandidates {
    /// History rows looked at per picker; the newest are the likely ones.
    static let scanned = 800
    /// How far back this app's latest pick may be for its Thread to count: older, and the Thread
    /// is no longer the task at hand.
    static let threadFreshness: TimeInterval = 14 * 86_400
    /// How many candidates ``FlixPickSuggestions/ranked`` keeps.
    static let rankedLimit = 10

    /// The best `limit` confident rows and the best ``rankedLimit`` candidates overall.
    static func suggestions(for context: FlixPickContext, limit: Int = FlixPickRanker.limit) -> FlixPickSuggestions {
        files(for: context, limit: limit)
    }

    /// Standardized paths never suggested, whichever source names them: every history row the
    /// sensitive guard flagged (not only the scanned ones, since a learned pick may name one).
    private static func sensitivePaths(_ context: FlixPickContext) -> Set<String> {
        guard !context.sensitive.isEmpty else { return [] }
        return Set(context.items.compactMap { item in
            context.sensitive.contains(item.id) ? item.path.map(FlixPaths.standardized) : nil
        })
    }

    /// Whether a path from any source may be suggested: not flagged sensitive (by a history row
    /// or by the guard's verdict for the path itself), not noise.
    private static func allowed(_ path: String, sensitive: Set<String>, context: FlixPickContext) -> Bool {
        let standardized = FlixPaths.standardized(path)
        return !sensitive.contains(standardized) && !context.isSensitivePath(standardized)
            && !(context.hidesNoise && FlixNoiseRules.isNoise(path: path))
    }

    // MARK: Open

    private static func files(for context: FlixPickContext, limit: Int) -> FlixPickSuggestions {
        var candidates: [(id: FlixItem, signals: FlixPickSignals)] = []
        var seen = Set<String>()
        let thread = latestPickThread(context)
        let sensitive = sensitivePaths(context)
        for item in context.items.prefix(scanned) {
            guard let path = item.path, item.link == nil, item.kind != .app, !context.sensitive.contains(item.id),
                  allowed(path, sensitive: sensitive, context: context), context.types.fits(item),
                  seen.insert(path).inserted else { continue }
            // A folder picked in a Save picker before DEE-169 is no reason to suggest it here.
            let pick = context.picks[path].flatMap { $0.isFolder ? nil : $0 }
            let kind = FlixDragMemory.kindClass(of: item)
            var signals = FlixPickSignals(pickedCount: pick?.count ?? 0, lastPicked: pick?.last,
                                          dragCount: context.dropCounts[kind] ?? 0, dragKind: kind,
                                          activity: item.activity, date: max(item.date, pick?.last ?? .distantPast))
            if let thread, thread.memberIDs.contains(item.id), thread.pickedPath != path { signals.threadName = thread.name }
            candidates.append((item, signals))
        }
        // Files picked here that the history no longer lists (it keeps 5,000 rows, Spotlight may
        // not report every open). Folders picked in Save pickers before DEE-169 are skipped.
        for (path, entry) in context.picks where !entry.isFolder && !seen.contains(path) {
            let ext = (path as NSString).pathExtension
            let type = UTType(filenameExtension: ext)
            guard context.types.fits(type: type, pathExtension: ext, isFolder: false),
                  allowed(path, sensitive: sensitive, context: context) else { continue }
            let item = FlixItem(path: path, name: (path as NSString).lastPathComponent,
                                kind: FlixItemKind.classify(contentType: type, isDirectory: false, isPackage: false,
                                                            isScreenshot: false),
                                activity: .opened, date: entry.last, contentTypeIdentifier: type?.identifier)
            candidates.append((item, FlixPickSignals(pickedCount: entry.count, lastPicked: entry.last, date: entry.last)))
        }
        let ranked = FlixPickRanker.rank(candidates, now: context.now, limit: rankedLimit)
            .compactMap { $0.id.path.map(FlixPaths.standardized) }
        let rows = FlixPickRanker.rank(candidates.filter(\.signals.isConfident), now: context.now, limit: limit).map { ranked in
            let item = ranked.id
            let parent = ((item.path ?? "") as NSString).deletingLastPathComponent
            return FlixPickRow(item: item, reason: reason(ranked.score.strongest, item: item, context: context),
                               location: breadcrumb(parent, home: context.home),
                               date: candidates.first { $0.id.id == item.id }?.signals.date ?? item.date)
        }
        return FlixPickSuggestions(rows: rows, ranked: ranked)
    }

    /// The Thread holding this app's most recent pick, so its other files read "Part of …". Only
    /// while that pick is at most ``threadFreshness`` old.
    private static func latestPickThread(_ context: FlixPickContext) -> (name: String, memberIDs: Set<FlixItem.ID>, pickedPath: String)? {
        guard let latest = context.picks.filter({ !$0.value.isFolder }).max(by: { $0.value.last < $1.value.last }),
              context.now.timeIntervalSince(latest.value.last) <= threadFreshness,
              let item = context.items.first(where: { $0.path == latest.key }),
              let thread = context.threads.first(where: { $0.memberIDs.contains(item.id) }) else { return nil }
        return (thread.name, Set(thread.memberIDs), latest.key)
    }

    // MARK: Text

    private static func reason(_ signal: FlixPickSignal, item: FlixItem, context: FlixPickContext) -> FlixPickReason {
        switch signal {
        case .picked(let count):
            return FlixPickReason(text: String(localized: .flixPickReasonPicked(count)), tone: .learned)
        case .thread(let name):
            return FlixPickReason(text: String(localized: .flixPickReasonThread(name)), tone: .context)
        case .new:
            let parent = ((item.path ?? "") as NSString).deletingLastPathComponent
            return FlixPickReason(text: String(localized: .flixPickReasonNew(folderName(parent, home: context.home))),
                                  tone: .new)
        case .dragged(let kind):
            return FlixPickReason(text: String(localized: .flixPickReasonSendsKind(FlixDragMemoryProvider.kindName(kind))),
                                  tone: .used)
        case .used(let activity):
            let text: LocalizedStringResource = switch activity {
            case .opened, .link: .flixPickReasonOpened
            case .saved: .flixPickReasonEdited
            case .downloaded: .flixPickReasonDownloaded
            case .created: .flixPickReasonAdded
            case .kept: .flixPickReasonKept
            }
            return FlixPickReason(text: String(localized: text), tone: .used)
        case .fits:
            return FlixPickReason(text: String(localized: .flixPickReasonFits(context.appName)), tone: .used)
        }
    }

    /// A folder's name, with iCloud Drive's container named as Finder names it.
    static func folderName(_ folder: String, home: String) -> String {
        if folder == home + "/Library/Mobile Documents/com~apple~CloudDocs" { return String(localized: .flixPickLocationICloud) }
        return FlixFolderNames.displayName(of: folder)
    }

    /// "Documents › Oak & Ash": the folder's last three places below the home folder, iCloud Drive,
    /// or the volume, from the path alone.
    static func breadcrumb(_ folder: String, home: String) -> String {
        let folder = FlixPaths.standardized(folder)
        let iCloud = home + "/Library/Mobile Documents/com~apple~CloudDocs"
        var names: [String] = []
        var current = folder
        while current != "/" && !current.isEmpty && names.count < 3 {
            // The home folder is named only for files right inside it.
            if current == home && !names.isEmpty { break }
            names.insert(folderName(current, home: home), at: 0)
            let parent = (current as NSString).deletingLastPathComponent
            if current == home || current == iCloud || parent == "/Volumes" { break }
            current = parent
        }
        return names.joined(separator: " › ")
    }
}
