import SwiftUI

/// The bar under the field (the mockup's `.scope`): the scope pills with their counts (none for an empty query), then
/// where clips stay and how long, with Pause or Resume; just "On this Mac" while Clipboard is off.
struct LookoutPanelScopeBar: View {
    let scopes: [LookoutPanelScope]
    let selected: LookoutPanelScope
    let counts: [LookoutPanelScope: Int]?
    let clipboard: LookoutPanelClipboardState
    let retention: ClipboardSettings.Retention
    let select: (LookoutPanelScope) -> Void
    let togglePause: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        HStack(spacing: 6) {
            ForEach(scopes, id: \.self) { scope in
                LookoutPanelScopePill(title: scope.title, count: counts?[scope], isSelected: scope == selected) {
                    select(scope)
                }
            }
            Spacer(minLength: 12)
            Label {
                Text(lockText).lineLimit(1)
            } icon: {
                Image(systemName: "lock")
            }
            .labelStyle(LookoutPanelLockLabelStyle())
            .font(.system(size: 11.5))
            .foregroundStyle(.tertiary)
            if clipboard.isOn {
                Button(action: togglePause) {
                    Text(clipboard == .paused ? .lookoutPanelResume : .lookoutPanelPause)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(style.chip, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.leading, 6)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: LookoutPanelStyle.scopeBarHeight)
        .overlay(alignment: .top) { Rectangle().fill(style.line).frame(height: 0.5) }
        .overlay(alignment: .bottom) { Rectangle().fill(style.line).frame(height: 0.5) }
    }

    private var lockText: LocalizedStringResource {
        guard clipboard.isOn else { return .lookoutPanelLockFiles }
        return switch retention {
        case .untilRemoved: .lookoutPanelLockClipsUntilRemoved
        default: .lookoutPanelLockClips(String(localized: retention.title))
        }
    }
}

/// One scope pill: its name and, after a search, how many results it holds.
private struct LookoutPanelScopePill: View {
    let title: LocalizedStringResource
    let count: Int?
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                if let count {
                    Text(count, format: .number)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
            .font(.system(size: 12))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(isSelected ? style.chipHigh : .clear, in: shape)
            .overlay { if isSelected { shape.strokeBorder(style.strongLine, lineWidth: 0.5) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A small lock before the words, as the mockup's `.lock`.
struct LookoutPanelLockLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 10, weight: .medium))
            configuration.title
        }
    }
}
