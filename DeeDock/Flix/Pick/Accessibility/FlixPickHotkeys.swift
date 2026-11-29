import Carbon
import CoreGraphics
import Foundation

/// ⌃1–⌃5 while Flix Pick's rail is on screen: the matching row is put into the picker and opened,
/// like an ⌥-click.
///
/// The picker's app keeps keyboard focus the whole time (the rail never takes it), so the keys are
/// read with an event tap on the login session rather than through a window. The tap exists only
/// while the rail shows beside an Open picker (`FlixPickCoordinator` calls ``start()`` and
/// ``stop()``), sees key-down events only, and looks at nothing but the key code and the modifier
/// flags of each. A ⌃-digit with a row behind it is swallowed so the picker never sees it; every
/// other key passes on unchanged, and no key is stored or reported. While Secure Event Input is on
/// (a password field), macOS delivers no keys to taps at all.
///
/// The keys are matched by position (`kVK_ANSI_1`…`kVK_ANSI_5`), the number row on every layout.
/// ⌃ alone was chosen because ⌘-digits switch the picker's view, ⌥-digits type characters into its
/// search field, and bare digits jump to files by name.
///
/// Needs Accessibility permission, which Pick needs anyway; without it the tap cannot be created
/// and the keys simply pass through. Main actor: the tap's run loop source is on the main run loop.
@MainActor
final class FlixPickHotkeys {
    /// Called with the zero-based row for ⌃1 (0) through ⌃5 (4). Returns whether that row exists,
    /// so the key is swallowed only when it did something.
    var pressed: ((Int) -> Bool)?

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    /// The key of the last ⌃-digit this tap swallowed, so only that key's repeats are swallowed too.
    private var swallowedKey: CGKeyCode?

    /// The key codes of 1–5 on the number row, in row order.
    nonisolated static let digitKeys: [CGKeyCode] = [
        CGKeyCode(kVK_ANSI_1), CGKeyCode(kVK_ANSI_2), CGKeyCode(kVK_ANSI_3), CGKeyCode(kVK_ANSI_4), CGKeyCode(kVK_ANSI_5),
    ]

    init() {}

    var isActive: Bool { tap != nil }

    /// Installs the tap. Does nothing when it already runs or macOS refuses it (no Accessibility).
    func start() {
        guard tap == nil else { return }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: flixPickHotkeyCallback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        tap = port
        self.source = source
    }

    /// Removes the tap; safe to call when none runs.
    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        CFMachPortInvalidate(tap)
        self.tap = nil
        source = nil
        swallowedKey = nil
    }

    /// The row a key-down asks for: ⌃ with no other modifier, on 1–5. Nil for every other key.
    nonisolated static func row(keyCode: CGKeyCode, flags: CGEventFlags) -> Int? {
        let modifiers = flags.intersection([.maskControl, .maskCommand, .maskAlternate, .maskShift])
        guard modifiers == .maskControl else { return nil }
        return digitKeys.firstIndex(of: keyCode)
    }

    /// The tap's handler, on the main run loop. Returns whether to swallow the event.
    fileprivate func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS turns a tap off when a callback is slow; this one stays wanted until stop().
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .keyDown:
            let keyCode = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
            // A held key repeats; only the first press acts. Repeats go where the first press went:
            // swallowed when it acted, passed on when it did not. Any new press forgets the last.
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 { return swallowedKey == keyCode }
            swallowedKey = nil
            guard let row = Self.row(keyCode: keyCode, flags: event.flags) else { return false }
            let acted = pressed?(row) ?? false
            swallowedKey = acted ? keyCode : nil
            return acted
        default:
            return false
        }
    }
}

/// The C callback for ``FlixPickHotkeys``. The tap's source is on the main run loop, so this runs
/// on the main thread.
private nonisolated func flixPickHotkeyCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                                                userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let swallow = MainActor.assumeIsolated {
        Unmanaged<FlixPickHotkeys>.fromOpaque(userInfo).takeUnretainedValue().handle(type, event)
    }
    return swallow ? nil : Unmanaged.passUnretained(event)
}
