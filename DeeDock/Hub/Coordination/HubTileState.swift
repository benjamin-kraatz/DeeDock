import Observation

/// What every dock's DOKK tile shows about the Hub: whether it is open, a pulse when a click
/// brings the open Hub forward, and file-transfer progress.
///
/// One instance is shared by all docks; the ``HubCoordinator`` writes it.
@MainActor @Observable
final class HubTileState {
    /// The Hub is open. The tile's halo brightens and grows.
    private(set) var isOpen = false
    /// The Hub has keyboard focus. The halo turns only then, because the window can stay open for
    /// hours and a turning halo costs every dock a frame each 1/30 s.
    private(set) var isFocused = false
    /// Incremented when a tile click brings the open Hub to the front; the tile pulses.
    private(set) var pulse = 0
    /// Overall progress of copies and moves in the Files tab, or nil when none run. Reading it
    /// inside a view body tracks the Files model, so the ring follows without polling.
    @ObservationIgnored var transferProgress: () -> Double? = { nil }

    init() {}

    /// Updates the open state. Only the Hub's owner calls this.
    func setOpen(_ open: Bool) {
        guard isOpen != open else { return }
        isOpen = open
        if !open { isFocused = false }
    }

    /// Updates the focus state. Only the Hub's owner calls this.
    func setFocused(_ focused: Bool) {
        let focused = focused && isOpen
        guard isFocused != focused else { return }
        isFocused = focused
    }

    /// Plays one tile pulse.
    func playPulse() { pulse += 1 }
}
