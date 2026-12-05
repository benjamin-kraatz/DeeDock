import SwiftUI

/// "Clipboard in Lookout" (the mockup's opt-in `.sheet`), over the dimmed panel: what Clipboard keeps and never keeps,
/// how long, which apps it never keeps copies from, where clips stay, then Not Now or Turn On (↩ and Esc work too).
///
/// The retention and app choices are saved as they're made; Turn On switches Clipboard on with them.
struct LookoutPanelOptInSheet: View {
    let model: LookoutPanelModel

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            Label {
                Text(.lookoutPanelSheetTitle)
            } icon: {
                Image(systemName: "list.clipboard").foregroundStyle(style.clip)
            }
            .font(.system(size: 16, weight: .semibold))
            .padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
            Text(.lookoutClipboardToggleDetail)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 14)
            LookoutPanelSheetPoint(symbol: "text.alignleft", text: .lookoutPanelSheetText)
            LookoutPanelSheetPoint(symbol: "shield", text: .lookoutPanelSheetNeverKept)
            LookoutPanelSheetPoint(symbol: "clock", text: .lookoutPanelSheetKeptFor)
            LookoutPanelSheetLabel(text: .lookoutPanelSheetRetention)
            Picker(selection: Binding(get: { model.clipboard.settings.retention },
                                      set: { model.clipboard.setRetention($0) })) {
                ForEach(ClipboardSettings.Retention.allCases, id: \.self) { retention in
                    Text(retention.title).tag(retention)
                }
            } label: {
                Text(.lookoutPanelSheetRetention)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            LookoutPanelSheetLabel(text: .lookoutClipboardExcludedTitle)
            LookoutPanelExcludedAppsList(clipboard: model.clipboard, addApp: model.addExcludedApp)
            Label {
                Text(.lookoutClipboardPrivacyNote)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "lock")
            }
            .labelStyle(LookoutPanelLockLabelStyle())
            .font(.system(size: 11.5))
            .foregroundStyle(.tertiary)
            .padding(.top, 14)
            HStack(spacing: 8) {
                Spacer()
                Button { model.showsOptInSheet = false } label: { Text(.lookoutPanelNotNow) }
                    .keyboardShortcut(.cancelAction)
                Button { model.turnOnClipboard() } label: { Text(.lookoutPanelTurnOn) }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.regular)
            .padding(.top, 16)
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .frame(width: 480)
        .background {
            shape.fill(Color(nsColor: .windowBackgroundColor).opacity(model.reduceTransparency ? 1 : 0.92))
        }
        .overlay { shape.strokeBorder(style.strongLine, lineWidth: 0.5) }
        .shadow(color: .black.opacity(scheme == .dark ? 0.55 : 0.25), radius: 30, y: 20)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

/// One point of the sheet: an icon and a sentence that starts in bold ("**Never kept:** …").
private struct LookoutPanelSheetPoint: View {
    let symbol: String
    let text: LocalizedStringResource

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .frame(width: 16)
                .accessibilityHidden(true)
            // The bold lead-in is Markdown in the catalog; AttributedString(localized:) reads it.
            Text(AttributedString(localized: text))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12.5))
        .foregroundStyle(.secondary)
        .padding(.bottom, 9)
    }
}

/// A small heading above a choice ("Keep clips for").
private struct LookoutPanelSheetLabel: View {
    let text: LocalizedStringResource

    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.tertiary)
            .padding(.top, 14)
            .padding(.bottom, 6)
    }
}
