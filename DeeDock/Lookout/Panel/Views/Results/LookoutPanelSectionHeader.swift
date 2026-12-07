import SwiftUI

/// A section's header (the mockup's `.sh`): Clipboard's glyph in purple for clip sections, Lookout's blue for "by
/// meaning", the title, how many strong rows (none for recent clips), a hairline, and "Paused · new copies are not
/// kept" while Clipboard is paused.
struct LookoutPanelSectionHeader: View {
    let kind: LookoutPanelSection.Kind
    let count: Int?
    let isPaused: Bool

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        HStack(spacing: 7) {
            if isClipSection {
                Image(systemName: "list.clipboard")
                    .font(.system(size: 11, weight: .semibold))
                    .accessibilityHidden(true)
            }
            Text(title)
                .fontWeight(.semibold)
            if let count {
                Text(count, format: .number)
                    .fontWeight(.medium)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
            Rectangle()
                .fill(style.line)
                .frame(height: 0.5)
                .frame(maxWidth: .infinity)
            if isPaused, isClipSection {
                Text(.lookoutPanelPausedAside)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var isClipSection: Bool { kind == .recent || kind == .clipboard }

    private var title: LocalizedStringResource {
        switch kind {
        case .recent: .lookoutPanelSectionRecent
        case .clipboard: .lookoutPanelSectionClipboard
        case .names: .lookoutPanelSectionNames
        case .meaning: .lookoutPanelSectionMeaning
        }
    }

    private var color: Color {
        switch kind {
        case .recent, .clipboard: LookoutPanelStyle(scheme).clip
        case .meaning: LookoutTheme(scheme).accent
        case .names: .secondary
        }
    }
}
