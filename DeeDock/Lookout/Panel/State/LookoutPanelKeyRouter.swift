import AppKit
import Carbon.HIToolbox

/// What a key press in the Lookout panel does (the mockup's key map).
nonisolated enum LookoutPanelCommand: Equatable, Sendable {
    /// ↑ (−1) and ↓ (+1).
    case moveSelection(Int)
    /// ↩: paste the selected clip in the app in front, or open the selected file.
    case primary
    /// ⌘↩: "Search with This" on a clip, "Find Similar" on a file.
    case searchWith
    /// ⌥↩: paste the answer (Slice 3's answer card).
    case pasteAnswer
    /// ⌘C on a row (the field has no selected text).
    case copy
    /// ⌘P on a clip.
    case togglePin
    /// ⌘S on a picture clip.
    case savePicture
    /// ⌘R on a file.
    case reveal
    /// ⌘⌫ on a clip.
    case delete
    /// ⌫ in an empty field with a chip.
    case removeChip
    /// ⇥ (forward) and ⇧⇥ (backward).
    case cycleScope(backwards: Bool)
    /// Esc: removes the chip, else closes.
    case escape
    /// ↩ in the opt-in sheet.
    case confirmSheet
    /// Esc in the opt-in sheet.
    case dismissSheet
}

/// Turns key presses into `LookoutPanelCommand`s. Pure: the panel's key monitor asks it before the search field sees
/// the event, and everything it returns nil for goes on to the field (typing, ←/→, ⌘A, ⌘C on selected text).
nonisolated enum LookoutPanelKeyRouter {
    /// What the panel is showing when the key goes down.
    struct Context: Equatable, Sendable {
        var sheetShown = false
        var hasChip = false
        var fieldIsEmpty = true
        /// The search field has selected text: ⌘C copies it rather than the row.
        var fieldHasSelection = false
        /// An input method is composing in the search field (marked text, as with Japanese or Chinese input): the
        /// keys it uses to pick, commit or cancel go to it untouched (`compositionKeys`).
        var fieldIsComposing = false
        /// What the selected row is; nil when nothing is.
        var selection: Selection?
    }

    enum Selection: Equatable, Sendable {
        case clip(isPicture: Bool)
        case file
    }

    /// The keys an input method needs while it composes: ↩ commits, Esc cancels, ⇥ and the arrows move between
    /// candidates, ⌫ and ⌦ edit the marked text. The panel's own meaning for them waits until composing ends.
    static let compositionKeys: Set<Int> = [kVK_Return, kVK_ANSI_KeypadEnter, kVK_Escape, kVK_Tab, kVK_UpArrow,
                                            kVK_DownArrow, kVK_LeftArrow, kVK_RightArrow, kVK_Delete,
                                            kVK_ForwardDelete]

    static func command(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, context: Context) -> LookoutPanelCommand? {
        if context.fieldIsComposing, compositionKeys.contains(Int(keyCode)) { return nil }
        let flags = modifiers.intersection([.command, .option, .control, .shift])
        // ⌃ keeps its text-field meaning (⌃P moves the caret up), so only ⌘ without ⌃ makes a shortcut.
        let command = flags.contains(.command) && !flags.contains(.control)
        let option = flags.contains(.option)
        let keyCode = Int(keyCode)

        if context.sheetShown {
            switch keyCode {
            case kVK_Escape: return .dismissSheet
            case kVK_Return, kVK_ANSI_KeypadEnter: return .confirmSheet
            default: return nil
            }
        }

        switch keyCode {
        case kVK_DownArrow: return flags.isEmpty ? .moveSelection(1) : nil
        case kVK_UpArrow: return flags.isEmpty ? .moveSelection(-1) : nil
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if command { return context.selection == nil ? nil : .searchWith }
            if option { return .pasteAnswer }
            return context.selection == nil ? nil : .primary
        case kVK_Tab: return command || option ? nil : .cycleScope(backwards: flags.contains(.shift))
        case kVK_Escape: return .escape
        case kVK_Delete:
            if command { return context.selection.map { if case .clip = $0 { .delete } else { nil } } ?? nil }
            return context.hasChip && context.fieldIsEmpty && flags.isEmpty ? .removeChip : nil
        default: break
        }

        guard command, !option else { return nil }
        switch keyCode {
        case kVK_ANSI_C:
            return context.selection == nil || context.fieldHasSelection ? nil : .copy
        case kVK_ANSI_P:
            if case .clip = context.selection { return .togglePin }
            return nil
        case kVK_ANSI_S:
            if case .clip(isPicture: true) = context.selection { return .savePicture }
            return nil
        case kVK_ANSI_R:
            return context.selection == .file ? .reveal : nil
        default:
            return nil
        }
    }
}
