import SwiftUI

/// Clipboard's state at the end of the query row (the mockup's `.status`): a dot and a word. Green "Lookout ready",
/// orange "Clipboard paused", grey "Clipboard off", and a breathing blue "Adding a clip…" while a copy is kept or
/// read (steady under Reduce Motion).
struct LookoutPanelStatusPill: View {
    let state: LookoutPanelClipboardState
    let isAdding: Bool
    let reduceMotion: Bool

    @Environment(\.colorScheme) private var scheme
    @State private var dim = false

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(dotColor)
                .frame(width: 7, height: 7)
                .opacity(breathes && dim ? 0.3 : 1)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .padding(.vertical, 4)
        .background(LookoutPanelStyle(scheme).chip, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .fixedSize()
        // The words change in place ("Lookout ready" ↔ "Adding a clip…"): they cross-fade, and the query row
        // animates the pill's new width (`LookoutPanelQueryRow`).
        .contentTransition(.opacity)
        .accessibilityElement(children: .combine)
        .onChange(of: breathes, initial: true) { _, breathes in
            dim = false
            guard breathes else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { dim = true }
        }
    }

    private var busy: Bool { state == .on && isAdding }
    private var breathes: Bool { busy && !reduceMotion }

    private var dotColor: Color {
        switch state {
        case .off: Color.secondary.opacity(0.5)
        case .paused: LookoutTheme.paused
        case .on: busy ? LookoutTheme(scheme).accent : LookoutTheme.ready
        }
    }

    private var title: LocalizedStringResource {
        switch state {
        case .off: .lookoutPanelStatusOff
        case .paused: .lookoutPanelStatusPaused
        case .on: busy ? .lookoutPanelStatusAdding : .lookoutPanelStatusReady
        }
    }
}
