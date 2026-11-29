import CoreGraphics
import Foundation
import Testing
@testable import DeeDock

/// Flix Pick's placement beside a picker and its ranking.
struct FlixPickTests {
    @Test func railFlipsLeftWhenThePickerReachesTheScreenEdge() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
        let picker = CGRect(x: 1440 - 760, y: 200, width: 740, height: 440)
        let side = FlixPickPlacement.side(picker: picker, visible: visible)
        #expect(side == .left)
        let closed = FlixPickPlacement.body(picker: picker, visible: visible, rows: 5, open: false, side: side)
        let open = FlixPickPlacement.body(picker: picker, visible: visible, rows: 5, open: true, side: side)
        // The edge next to the picker stays put while the rail opens away from it.
        #expect(closed.maxX == picker.minX - FlixPickPlacement.gap)
        #expect(open.maxX == closed.maxX)
        #expect(open.maxY == picker.maxY - FlixPickPlacement.topInset)
    }

    @Test func picksInThisAppOutrankAFileOpenedAMinuteAgo() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let picked = FlixPickSignals(pickedCount: 2, lastPicked: now.addingTimeInterval(-3 * 86_400),
                                     activity: .opened, date: now.addingTimeInterval(-3 * 86_400))
        let fresh = FlixPickSignals(activity: .opened, date: now.addingTimeInterval(-60))
        let ranked = FlixPickRanker.rank([(id: "fresh", signals: fresh), (id: "picked", signals: picked)], now: now)
        #expect(ranked.map(\.id) == ["picked", "fresh"])
        #expect(ranked.first?.score.strongest == .picked(2))
    }

    @Test func recencyAloneKeepsTheRailHiddenButStillRanksTheFile() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let path = "/Users/x/Documents/Report.pdf"
        let item = FlixItem(path: path, name: "Report.pdf", kind: .document, activity: .opened,
                            date: now.addingTimeInterval(-60), contentTypeIdentifier: "com.adobe.pdf")
        var context = FlixPickContext(appName: "Preview", types: .anything, items: [item], picks: [:], dropCounts: [:],
                                      threads: [], sensitive: [], hidesNoise: false, now: now)
        let fresh = FlixPickCandidates.suggestions(for: context)
        #expect(fresh.rows.isEmpty)
        #expect(fresh.ranked == [path])
        context.picks = [path: FlixPickMemory.Entry(count: 1, last: now.addingTimeInterval(-86_400), isFolder: false)]
        #expect(FlixPickCandidates.suggestions(for: context).rows.map(\.path) == [path])
    }

    @Test func cancelAfterFlixPicksOwnConfirmWins() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var evidence = FlixPickClosingEvidence(placedByFlix: "/Users/x/Documents/Report.pdf")
        evidence.confirmedByFlix = ("/Users/x/Documents/Report.pdf", now.addingTimeInterval(-1))
        evidence.lastPress = (.cancel, 1, now.addingTimeInterval(-0.5))
        let result = FlixPickClosing.outcome(evidence, closedAt: now)
        #expect(result.outcome == .cancelled && result.chosen == nil)
    }
}
