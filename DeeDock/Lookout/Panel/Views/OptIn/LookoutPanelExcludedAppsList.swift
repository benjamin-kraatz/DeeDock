import SwiftUI

/// "Don't keep copies from" in the opt-in sheet (the mockup's `.apps`): each listed app with its switch, then "Add
/// App…". Settings' Clipboard card has the same list with icons and a remove button.
struct LookoutPanelExcludedAppsList: View {
    let clipboard: LookoutClipboard
    let addApp: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(clipboard.settings.excludedApps) { app in
                HStack(spacing: 8) {
                    Text(verbatim: app.name)
                    Spacer()
                    Toggle(isOn: Binding(get: { app.isExcluded }, set: { clipboard.setExcluded(app.bundleID, $0) })) {
                        Text(.lookoutClipboardExcludeAppNamed(app.name))
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                Rectangle().fill(style.line).frame(height: 0.5)
            }
            Button(action: addApp) {
                Label {
                    Text(.lookoutClipboardAddApp)
                } icon: {
                    Image(systemName: "plus")
                }
                .labelStyle(LookoutPanelLockLabelStyle())
                .foregroundStyle(Color.accentColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .font(.system(size: 12.5))
        .background(style.card, in: shape)
        .overlay { shape.strokeBorder(style.line, lineWidth: 0.5) }
    }
}
