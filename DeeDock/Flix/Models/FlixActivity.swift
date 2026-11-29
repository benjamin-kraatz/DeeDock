import Foundation

/// What happened to an item most recently, as the sources reported it.
///
/// Each item carries only its latest activity: opening a file you downloaded earlier turns it into
/// an "Opened" item and moves it to the top. The raw values are persisted in the history file, so
/// they must never change.
nonisolated enum FlixActivity: String, Codable, CaseIterable, Sendable {
    /// You opened it (Spotlight's last-used date moved).
    case opened
    /// It arrived in a watched folder from the web.
    case downloaded
    /// It appeared in a watched folder: a screenshot, an export, a new file.
    case created
    /// An existing file in a watched folder was written again.
    case saved
    /// A web page Flix Files kept. Only rows Flix Files saved (it was removed) carry it.
    case link
    /// Dropped on Flix Files' tile or panel to keep it. Only rows Flix Files saved carry it.
    case kept
}
