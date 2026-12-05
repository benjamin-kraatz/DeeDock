import Carbon
import SwiftUI

/// The combinations offered for opening the Lookout panel (DEE-174). Saved by raw value in `ClipboardSettings`.
///
/// A few presets rather than a shortcut recorder: ⌥Space stays on the list for people whose launcher doesn't hold
/// it, and another app holding a preset shows up as Settings' conflict line. This is the one place that knows a preset's keys and how it's
/// written, so Settings, the menu bar item and the conflict line always name the combination DOKK registers.
nonisolated enum LookoutPanelShortcutPreset: String, Codable, CaseIterable, Sendable, Identifiable {
    /// ⌥⇧⌘L, the default: launchers such as Raycast and Alfred commonly take ⌥Space and ⌘Space.
    case optionShiftCommandL
    /// ⌃⇧Space.
    case controlShiftSpace
    /// ⌥Space. It types a non-breaking space in text fields while DOKK doesn't hold it.
    case optionSpace

    static let `default` = Self.optionShiftCommandL

    var id: Self { self }

    /// A modifier of a preset, in the order macOS writes them.
    nonisolated enum Modifier: CaseIterable, Sendable {
        case control, option, shift, command

        var glyph: String {
            switch self {
            case .control: "⌃"
            case .option: "⌥"
            case .shift: "⇧"
            case .command: "⌘"
            }
        }
    }

    /// The key pressed with the modifiers.
    nonisolated enum Key: Sendable {
        case space
        case letterL
    }

    var modifiers: Set<Modifier> {
        switch self {
        case .optionShiftCommandL: [.option, .shift, .command]
        case .controlShiftSpace: [.control, .shift]
        case .optionSpace: [.option]
        }
    }

    var key: Key {
        switch self {
        case .optionShiftCommandL: .letterL
        case .controlShiftSpace, .optionSpace: .space
        }
    }

    /// The virtual key code for `RegisterEventHotKey`.
    var carbonKeyCode: UInt32 {
        switch key {
        case .space: UInt32(kVK_Space)
        case .letterL: UInt32(kVK_ANSI_L)
        }
    }

    /// The Carbon modifier mask for `RegisterEventHotKey`.
    var carbonModifiers: UInt32 {
        modifiers.reduce(0) { mask, modifier in
            switch modifier {
            case .control: mask | UInt32(controlKey)
            case .option: mask | UInt32(optionKey)
            case .shift: mask | UInt32(shiftKey)
            case .command: mask | UInt32(cmdKey)
            }
        }
    }

    /// The combination as a menu item's key equivalent. Display only: menu bar menus answer key equivalents only
    /// while they're open, and the Carbon hot key does the work.
    var keyboardShortcut: KeyboardShortcut {
        let modifiers = modifiers.reduce(into: EventModifiers()) { result, modifier in
            switch modifier {
            case .control: result.insert(.control)
            case .option: result.insert(.option)
            case .shift: result.insert(.shift)
            case .command: result.insert(.command)
            }
        }
        return switch key {
        case .space: KeyboardShortcut(.space, modifiers: modifiers)
        case .letterL: KeyboardShortcut("l", modifiers: modifiers)
        }
    }

    /// The combination as copy shows it, modifiers in macOS's order ⌃⌥⇧⌘: "⌥⇧⌘L", "⌃⇧Space". The glyphs and the
    /// letter stay as they are in every language; the space bar's name is localized, as macOS menus write it.
    var displayText: String {
        let glyphs = Modifier.allCases.filter(modifiers.contains).map(\.glyph).joined()
        return glyphs + keyName
    }

    private var keyName: String {
        switch key {
        case .space: String(localized: .lookoutPanelShortcutKeySpace)
        case .letterL: "L"
        }
    }
}
