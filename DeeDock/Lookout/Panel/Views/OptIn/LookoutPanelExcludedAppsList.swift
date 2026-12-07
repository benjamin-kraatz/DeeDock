import SwiftUI

/// "Don't keep copies from" in the opt-in sheet (the mockup's `.apps`): each listed app with its icon and switch, then
/// "Add App…". Settings' Clipboard card has the same list with a remove button.
///
/// The sheet has to fit the panel, so past `visibleRows` apps the rows scroll in place and "Add App…" stays under
/// them.
struct LookoutPanelExcludedAppsList: View {
    let clipboard: LookoutClipboard
    let addApp: () -> Void

    @Environment(\.colorScheme) private var scheme

    /// Rows shown before the list scrolls; the half row says there are more.
    private static let visibleRows: CGFloat = 3.5
    private static let rowHeight: CGFloat = 28

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let apps = clipboard.settings.excludedApps
        VStack(alignment: .leading, spacing: 0) {
            if CGFloat(apps.count) > Self.visibleRows + 0.5 {
                ScrollView { rows(apps) }
                    .frame(height: Self.visibleRows * (Self.rowHeight + 0.5))
            } else {
                rows(apps)
            }
            Button(action: addApp) {
                Label {
                    Text(.lookoutClipboardAddApp)
                } icon: {
                    Image(systemName: "plus")
                }
                .labelStyle(LookoutPanelLockLabelStyle())
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: Self.rowHeight, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.lookoutPanelPress)
        }
        .font(.system(size: 12.5))
        .background(style.card, in: shape)
        .clipShape(shape)
        .overlay { shape.strokeBorder(style.line, lineWidth: 0.5) }
    }

    private func rows(_ apps: [ClipboardSettings.ExcludedApp]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(apps) { app in
                LookoutPanelExcludedAppRow(
                    app: app, icon: clipboard.isPreview ? nil : LookoutClipboardAppIcon.image(for: app.bundleID),
                    setExcluded: { clipboard.setExcluded(app.bundleID, $0) })
                    .frame(height: Self.rowHeight)
                Rectangle().fill(LookoutPanelStyle(scheme).line).frame(height: 0.5)
            }
        }
    }
}

/// One app of the sheet's list: its icon (a generic one in previews, or when the app isn't installed), its name as
/// macOS gives it, and the switch.
private struct LookoutPanelExcludedAppRow: View {
    let app: ClipboardSettings.ExcludedApp
    let icon: NSImage?
    let setExcluded: (Bool) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().interpolation(.high)
                } else {
                    Image(systemName: "app.dashed").font(.system(size: 14)).foregroundStyle(.tertiary)
                }
            }
            .frame(width: 18, height: 18)
            .accessibilityHidden(true)
            Text(verbatim: app.name)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            Toggle(isOn: Binding(get: { app.isExcluded }, set: setExcluded)) {
                Text(.lookoutClipboardExcludeAppNamed(app.name))
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
        }
        .padding(.horizontal, 10)
    }
}
