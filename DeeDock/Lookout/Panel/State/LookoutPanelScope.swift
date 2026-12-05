import Foundation

/// The Lookout panel's scope pills: what the list shows. ⇥ and ⇧⇥ cycle through them; Clipboard is offered only while
/// Clipboard is on.
nonisolated enum LookoutPanelScope: String, CaseIterable, Hashable, Sendable {
    case all
    case clipboard
    case files
    /// Picture clips and picture files only.
    case pictures

    /// The scopes offered, in pill order.
    static func available(clipboardOn: Bool) -> [LookoutPanelScope] {
        clipboardOn ? allCases : [.all, .files, .pictures]
    }

    /// The scope ⇥ (or ⇧⇥ when `backwards`) moves to.
    func next(clipboardOn: Bool, backwards: Bool = false) -> LookoutPanelScope {
        let scopes = Self.available(clipboardOn: clipboardOn)
        guard let index = scopes.firstIndex(of: self) else { return .all }
        let step = backwards ? scopes.count - 1 : 1
        return scopes[(index + step) % scopes.count]
    }

    /// The list shows clips in this scope.
    var showsClips: Bool { self != .files }
    /// The list shows files in this scope.
    var showsFiles: Bool { self != .clipboard }
    /// Only pictures count.
    var picturesOnly: Bool { self == .pictures }

    var title: LocalizedStringResource {
        switch self {
        case .all: .lookoutPanelScopeAll
        case .clipboard: .lookoutPanelScopeClipboard
        case .files: .lookoutPanelScopeFiles
        case .pictures: .lookoutPanelScopePictures
        }
    }
}
