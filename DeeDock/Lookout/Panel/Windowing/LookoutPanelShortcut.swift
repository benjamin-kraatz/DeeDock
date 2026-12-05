import AppKit
import Carbon

/// The global shortcut that opens and closes the Lookout panel (DEE-174): the `LookoutPanelShortcutPreset` chosen in
/// Settings, ⌥⇧⌘L by default.
///
/// The same mechanism as Radar's and Robi's shortcuts: a Carbon hot key on the application event target, which needs
/// no event-monitor permission. Registration fails when another app holds the combination (launchers such as Raycast
/// or Alfred often hold ⌥Space); Settings then says so. The handler passes on events with any other ID, so the
/// shortcuts sharing the target (Radar 16 and 18, Robi 17) keep working.
@MainActor
final class LookoutPanelShortcut {
    private static let signature: OSType = 0x44445352
    private static let identifier: UInt32 = 19

    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var action: (() -> Void)?

    /// The preset DOKK holds; nil when none is registered.
    private(set) var registeredPreset: LookoutPanelShortcutPreset?

    /// Installs the handler and registers `preset`, releasing an earlier registration first.
    ///
    /// - Returns: False when another app holds the combination (nothing stays installed then).
    @discardableResult
    func start(_ preset: LookoutPanelShortcutPreset, action: @escaping () -> Void) -> Bool {
        stop()
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                // Literals: a C callback cannot read the main-actor statics.
                id.signature == 0x44445352, id.id == 19
            else { return OSStatus(eventNotHandledErr) }
            // Carbon dispatches application event handlers on the main event loop.
            MainActor.assumeIsolated {
                Unmanaged<LookoutPanelShortcut>.fromOpaque(context).takeUnretainedValue().action?()
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard installed == noErr else { stop(); return false }
        let registered = RegisterEventHotKey(preset.carbonKeyCode, preset.carbonModifiers,
            EventHotKeyID(signature: Self.signature, id: Self.identifier), GetApplicationEventTarget(), 0, &hotKey)
        guard registered == noErr else { stop(); return false }
        registeredPreset = preset
        return true
    }

    /// Releases the combination and removes the handler.
    func stop() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
        hotKey = nil; handler = nil; action = nil; registeredPreset = nil
    }
}
