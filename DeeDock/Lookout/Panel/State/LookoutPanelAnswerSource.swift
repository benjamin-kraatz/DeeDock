import Foundation

/// One result the answer card (DEE-174 Slice 3) may read: a strong clip or file in the panel's list, with the text it
/// holds. `LookoutPanelModel.answerSources(limit:)` makes them in list order.
nonisolated struct LookoutPanelAnswerSource: Identifiable, Equatable, Sendable {
    nonisolated enum Kind: Equatable, Sendable {
        case clip(ClipKind)
        case file
    }

    /// The row, for `LookoutPanelModel.select(_:)` when a source chip is clicked.
    let id: LookoutPanelItemID
    let kind: Kind
    /// What a source chip says: a clip's first line or "Picture", a file's name.
    let title: String
    /// The app a clip was copied from, never translated; nil for a file or when unknown.
    let appName: String?
    /// The text the answer may use and its quote must be found in: a text clip's stored text, a picture clip's text
    /// read in it, a file's snippet or stored excerpt. Never empty.
    let text: String
}
