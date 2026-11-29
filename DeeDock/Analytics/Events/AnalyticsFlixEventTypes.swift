import Foundation

// Flix's analytics vocabulary: Flix Pick's events and the background history's counters. Every
// value is a closed token, a Bool, or an exact number; nothing here can hold a file name, a path, a
// URL or host, an app name, a bundle ID, or a window title. App identity is reduced on the Mac to
// `FlixAppCategory`. `docs/ANALYTICS.md` (`### Flix Pick`) lists every event and must change
// together with this file.

/// The app that showed a picker, as a category only (see `FlixAppCategory`).
extension FlixAppCategory: AnalyticsToken {}

nonisolated enum AnalyticsFlixAccessResult: String, AnalyticsToken {
    case granted, denied
}

/// A watched folder, by well-known place only.
nonisolated enum AnalyticsFlixFolder: String, AnalyticsToken {
    case desktop, documents, downloads, icloudDrive = "icloud_drive", other
}

// MARK: - Flix Pick

/// Which system picker Flix Pick sat beside. Only Open pickers since DEE-169; the property is kept
/// so older `save` events stay comparable.
nonisolated enum AnalyticsFlixPickerKind: String, AnalyticsToken {
    case open

    init(_ kind: FlixPickPickerKind) {
        switch kind {
        case .open: self = .open
        }
    }
}

/// How a Flix Pick row was used: a click selects, ⌥-click, double-click, and ⌃1–⌃5 (`keyboard`)
/// also press the picker's default button, a drag drops it in, and a VoiceOver action does either.
nonisolated enum AnalyticsFlixPickTrigger: String, AnalyticsToken {
    case click, optionClick = "option_click", doubleClick = "double_click", drag, accessibility, keyboard

    init(_ trigger: FlixPickTrigger) {
        switch trigger {
        case .click: self = .click
        case .optionClick: self = .optionClick
        case .doubleClick: self = .doubleClick
        case .drag: self = .drag
        case .accessibility: self = .accessibility
        case .keyboard: self = .keyboard
        }
    }
}

/// How the pick reached the picker: the listed row selected in place, Go to Folder, a drop, or
/// nothing to do because the picker already showed it.
nonisolated enum AnalyticsFlixPickRoute: String, AnalyticsToken {
    case listedRow = "listed_row", goToFolder = "go_to_folder", drag, alreadyThere = "already_there"
}

nonisolated enum AnalyticsFlixPickResult: String, AnalyticsToken {
    case selected, failed
}

/// Why a pick did not reach the picker, or was selected without pressing the default button.
nonisolated enum AnalyticsFlixPickFailure: String, AnalyticsToken {
    /// A password field had the keyboard (Secure Event Input), so no key could be sent.
    case secureInput = "secure_input"
    /// A modifier was still held two seconds after the click.
    case modifiersHeld = "modifiers_held"
    /// The picker's app was no longer in front, or the picker lost focus.
    case notFrontmost = "not_frontmost"
    /// Go to Folder did not open, or its field could not be filled.
    case noPathField = "no_path_field"
    /// The picker did not show the file or folder afterwards (a missing path, or a view whose
    /// selection cannot be read), so the default button was not pressed.
    case notVerified = "not_verified"
    case pickerClosed = "picker_closed"
}

/// How a picker Flix Pick sat beside was closed.
nonisolated enum AnalyticsFlixPickOutcome: String, AnalyticsToken {
    /// Confirmed with a file or folder Flix Pick put there.
    case pickedViaFlixPick = "picked_via_flix_pick"
    /// Confirmed with something chosen in the picker itself.
    case pickedElsewhere = "picked_elsewhere"
    case cancelled
    /// Closed by the keyboard or another way Flix Pick cannot tell apart.
    case unknown
}

/// Why the rail stayed hidden beside a picker (`flix_pick_no_candidates`).
nonisolated enum AnalyticsFlixPickHiddenReason: String, AnalyticsToken {
    /// No file fit the app at all.
    case noCandidates = "no_candidates"
    /// Files fit, but none was picked here before or shares a Thread with the latest pick.
    case notConfident = "not_confident"
}

/// Where the chosen file stood in Flix Pick's suggestions (`FlixPickStanding.Source`).
nonisolated enum AnalyticsFlixPickChosenSource: String, AnalyticsToken {
    case row, candidate, history, untracked, none

    init(_ source: FlixPickStanding.Source) {
        switch source {
        case .row: self = .row
        case .candidate: self = .candidate
        case .history: self = .history
        case .untracked: self = .untracked
        case .none: self = .none
        }
    }
}

/// `flix_pick_picker_closed`: an Open picker Flix Pick followed closed, whether its rail showed or
/// not. Ranks are 1-based; the file itself is never sent.
nonisolated struct AnalyticsFlixPickClosing: Equatable, Sendable {
    var picker: AnalyticsFlixPickerKind
    var outcome: AnalyticsFlixPickOutcome
    /// The rail was on screen for this picker.
    var shown: Bool
    /// The chosen file's place among the shown rows.
    var chosenRank: Int?
    /// Its place among the best ten candidates, shown or not.
    var candidateRank: Int?
    var chosenSource: FlixPickStanding.Source

    var properties: AnalyticsProperties {
        ["picker_kind": .init(picker), "outcome": .init(outcome), "shown": .init(shown),
         "chosen_rank": chosenRank.map(AnalyticsValue.init), "candidate_rank": candidateRank.map(AnalyticsValue.init),
         "chosen_source": .init(AnalyticsFlixPickChosenSource(chosenSource))]
    }
}

/// `flix_pick_used`: one click, ⌥-click, double-click, ⌃1–⌃5, drag, or VoiceOver action on a row.
nonisolated struct AnalyticsFlixPickUse: Equatable, Sendable {
    var picker: AnalyticsFlixPickerKind
    /// 1-based.
    var rank: Int
    var trigger: AnalyticsFlixPickTrigger
    var route: AnalyticsFlixPickRoute
    var confirmed: Bool
    var result: AnalyticsFlixPickResult
    var failure: AnalyticsFlixPickFailure?
    var durationMs: Int

    var properties: AnalyticsProperties {
        ["picker_kind": .init(picker), "rank": .init(rank), "trigger": .init(trigger), "route": .init(route),
         "confirmed": .init(confirmed), "result": .init(result), "failure_reason": failure.map(AnalyticsValue.init),
         "duration_ms": .init(durationMs)]
    }
}

// MARK: - Counters

/// The background history's counters in `usage_summary`.
nonisolated enum AnalyticsFlixCounter: String, Sendable {
    case itemsOpened = "flix_items_opened", itemsDownloaded = "flix_items_downloaded", itemsNew = "flix_items_new"
    case itemsSaved = "flix_items_saved"
    case noiseFiltered = "flix_noise_filtered", captionsGenerated = "flix_captions_generated"
    case aiCacheHits = "flix_ai_cache_hits", aiFailures = "flix_ai_failures"
}

extension Analytics {
    /// Adds one Flix counter.
    static func count(_ counter: AnalyticsFlixCounter, by amount: Int = 1) {
        count(.flix(counter), by: amount)
    }
}
