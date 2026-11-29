import Foundation

/// Picks the lines of expiring day files that belong to labelled windows, so retention can keep them in
/// `app-health-labelled.jsonl` while the rest of the day goes. Pure over bytes, so the rules are testable.
///
/// A line is kept when it is a `prompt` or `label`, or when its `ts` falls inside a label window and it is a
/// `tick`, an `event`, or a `sample` of the labelled app. Kept lines are copied byte for byte, so the archive reads
/// exactly like a day file.
///
/// A window's rows can sit in the file before the label's own file: rows written live before midnight, labelled
/// just after it. The store therefore collects windows from the expiring files and from the first file it keeps
/// after them, and moves only rows of the expiring files.
nonisolated enum AppHealthLabelledArchive {
    /// The archive's file name, next to the day files. `AppHealthDay(fileName:)` does not parse it, so the
    /// day-based rules never touch it.
    static let fileName = "app-health-labelled.jsonl"
    /// The most the archive may hold, in decimal bytes. It counts toward `AppHealthRetention.maximumBytes`, so day
    /// files always keep the rest of the budget. At about 10 kB per labelled window this is roughly 2,000 labels.
    static let maximumBytes: Int64 = 20_000_000

    /// One labelled window: the app and the label's `from`…`to`, in Unix seconds.
    struct Window: Hashable, Sendable {
        let app: String
        let from: Double
        let to: Double
    }

    /// Slack around a window so a tick at its edge survives the millisecond rounding of `ts`, `from`, and `to`.
    private static let edgeSlack = 1.0

    /// Only the fields this needs; every other key in a line is ignored.
    private struct Probe: Decodable {
        let type: String
        let ts: Double
        let app: String?
        let from: Double?
        let to: Double?
    }

    /// Every label window in `file`, a whole JSON Lines file.
    static func windows(in file: Data) -> [Window] {
        let decoder = JSONDecoder()
        let marker = Data(#""type":"label""#.utf8)
        // Only label lines matter, so skip decoding every other line.
        return lines(of: file).compactMap { line in
            guard line.range(of: marker) != nil,
                  let probe = try? decoder.decode(Probe.self, from: line), probe.type == "label",
                  let app = probe.app, let from = probe.from, let to = probe.to else { return nil }
            return Window(app: app, from: from, to: to)
        }
    }

    /// The lines of `file` to keep, each followed by a newline, in file order. Empty when nothing qualifies.
    static func linesToKeep(in file: Data, windows: [Window]) -> Data {
        let decoder = JSONDecoder()
        var kept = Data()
        for line in lines(of: file) {
            guard let probe = try? decoder.decode(Probe.self, from: line), keeps(probe, windows: windows) else { continue }
            kept.append(line)
            kept.append(0x0A)
        }
        return kept
    }

    private static func keeps(_ probe: Probe, windows: [Window]) -> Bool {
        switch probe.type {
        case "prompt", "label":
            return true
        case "tick", "event", "sample":
            return windows.contains { window in
                guard (window.from - edgeSlack)...(window.to + edgeSlack) ~= probe.ts else { return false }
                return probe.type != "sample" || probe.app == window.app
            }
        default:
            return false
        }
    }

    private static func lines(of file: Data) -> [Data] {
        file.split(separator: 0x0A, omittingEmptySubsequences: true)
    }
}
