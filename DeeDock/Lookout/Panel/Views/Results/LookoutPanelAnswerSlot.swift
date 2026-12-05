import SwiftUI

/// Where the answer card goes (DEE-174 Slice 3): above the results, below the field. Empty until answers exist.
///
/// Slice 3 replaces the body with its card. What it has to work with is on `LookoutPanelModel`: `answerQuery` (the
/// question, nil for a chip), `resultsRevision` (bumped as results publish), `answerSources(limit:)` (the strong
/// results in list order with their text), `select(_:)` (a source chip selects its row), `copyText(_:)` and
/// `pasteText(_:)` (Copy and "Paste in …"), `pasteAnswer` (⌥↩ is routed there), `queryDidChange` (cancel a pending
/// answer), `frontAppName` and `reduceMotion`.
struct LookoutPanelAnswerSlot: View {
    let model: LookoutPanelModel

    var body: some View {
        EmptyView()
    }
}
