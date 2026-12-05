import SwiftUI

/// The bar under the field (the mockup's `.scope`): the scope pills with their counts (none for an empty query), then
/// where clips stay and how long, with Pause or Resume; just "On this Mac" while Clipboard is off.
///
/// The "on" pill's fill glides from scope to scope (one matched geometry). On a narrow panel the pills and the button
/// keep their size and the lock note gives way.
struct LookoutPanelScopeBar: View {
    let scopes: [LookoutPanelScope]
    let selected: LookoutPanelScope
    let counts: [LookoutPanelScope: Int]?
    let clipboard: LookoutPanelClipboardState
    let retention: ClipboardSettings.Retention
    var reduceMotion = false
    let select: (LookoutPanelScope) -> Void
    let togglePause: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Namespace private var pill

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(scopes, id: \.self) { scope in
                    LookoutPanelScopePill(title: scope.title, count: counts?[scope], isSelected: scope == selected,
                                          highlight: pill, reduceMotion: reduceMotion) {
                        select(scope)
                    }
                }
            }
            .animation(LookoutPanelMotion.selection(reduceMotion: reduceMotion), value: selected)
            .fixedSize()
            Spacer(minLength: 12)
            Label {
                Text(lockText).lineLimit(1).truncationMode(.tail)
            } icon: {
                Image(systemName: "lock")
            }
            .labelStyle(LookoutPanelLockLabelStyle())
            .font(.system(size: 11.5))
            .foregroundStyle(.tertiary)
            .layoutPriority(-1)
            if clipboard.isOn {
                LookoutPanelPauseButton(isPaused: clipboard == .paused, action: togglePause)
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

/// One scope pill: its name and, after a search, how many results it holds. The selected one carries the shared
/// highlight; the others show a quiet fill under the pointer.
private struct LookoutPanelScopePill: View {
    let title: LocalizedStringResource
    let count: Int?
    let isSelected: Bool
    let highlight: Namespace.ID
    let reduceMotion: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .foregroundStyle(isSelected || hovered ? .primary : .secondary)
                if let count {
                    Text(count, format: .number)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(count)))
                        .animation(LookoutPanelMotion.status(reduceMotion: reduceMotion), value: count)
                }
            }
            .font(.system(size: 12))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                if isSelected {
                    shape.fill(style.chipHigh)
                        .overlay { shape.strokeBorder(style.strongLine, lineWidth: 0.5) }
                        .matchedGeometryEffect(id: "scope", in: highlight)
                } else if hovered {
                    shape.fill(style.chip)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.lookoutPanelPress)
        .onHover { hovered = $0 }
        .animation(LookoutPanelMotion.hover, value: hovered)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Pause or Resume at the end of the bar (the mockup's `.pausebtn`).
private struct LookoutPanelPauseButton: View {
    let isPaused: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        Button(action: action) {
            Text(isPaused ? .lookoutPanelResume : .lookoutPanelPause)
                .font(.system(size: 11.5))
                .foregroundStyle(hovered ? .primary : .secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(hovered ? style.chipHigh : style.chip, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.lookoutPanelPress)
        .fixedSize()
        .onHover { hovered = $0 }
        .animation(LookoutPanelMotion.hover, value: hovered)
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
