import AppKit
import SwiftUI

/// "Don't keep copies from": the apps whose copies Clipboard never keeps, each with a switch and a way to take it off
/// the list, then "Add App…" (the mockup's opt-in sheet list). Shown while Clipboard is on.
struct LookoutClipboardExcludedAppsCard: View {
    let clipboard: LookoutClipboard

    @State private var picker = ClipboardAppPicker()

    var body: some View {
        SettingsCard(title: .lookoutClipboardExcludedTitle, footnote: .lookoutClipboardExcludedFootnote,
                     dividerInset: SettingsMetrics.rowInset + 30) {
            ForEach(clipboard.settings.excludedApps) { app in
                LookoutClipboardExcludedAppRow(
                    app: app, icon: clipboard.isPreview ? nil : LookoutClipboardAppIcon.image(for: app.bundleID),
                    setExcluded: { clipboard.setExcluded(app.bundleID, $0) },
                    remove: { clipboard.removeExcludedApp(app.bundleID) })
            }
            HStack {
                Button(.lookoutClipboardAddApp) {
                    Task {
                        guard let url = await picker.chooseApp() else { return }
                        clipboard.addExcludedApp(at: url)
                    }
                }
                .buttonStyle(.link)
                Spacer()
            }
            .padding(.horizontal, SettingsMetrics.rowInset)
            .frame(minHeight: SettingsMetrics.rowMinimumHeight)
        }
    }
}

/// One app of the list: its icon and name, the switch, and the remove button.
struct LookoutClipboardExcludedAppRow: View {
    let app: ClipboardSettings.ExcludedApp
    /// The app's icon; nil draws a generic one (previews, or an app that isn't installed).
    let icon: NSImage?
    let setExcluded: (Bool) -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: "app.dashed").font(.system(size: 17)).foregroundStyle(.secondary)
                }
            }
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
            Text(verbatim: app.name)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(isOn: Binding(get: { app.isExcluded }, set: setExcluded)) {
                Text(.lookoutClipboardExcludeAppNamed(app.name))
            }
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            Button(action: remove) {
                Image(systemName: "minus.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(Text(.lookoutClipboardRemoveAppNamed(app.name)))
            .accessibilityLabel(Text(.lookoutClipboardRemoveAppNamed(app.name)))
        }
        .padding(.horizontal, SettingsMetrics.rowInset)
        .padding(.vertical, SettingsMetrics.rowVerticalInset)
        .frame(minHeight: SettingsMetrics.rowMinimumHeight)
        .accessibilityElement(children: .contain)
    }
}

/// An installed app's icon by bundle identifier, from Launch Services.
@MainActor
enum LookoutClipboardAppIcon {
    static func image(for bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

#if DEBUG
#Preview("Excluded apps") {
    LookoutClipboardExcludedAppsCard(clipboard: .preview(settings: .previewOn))
        .padding(SettingsMetrics.pageInset)
        .frame(width: 680)
}

#Preview("Excluded apps · German, dark") {
    LookoutClipboardExcludedAppsCard(clipboard: .preview(settings: .previewOn))
        .padding(SettingsMetrics.pageInset)
        .frame(width: 680)
        .environment(\.locale, Locale(identifier: "de"))
        .preferredColorScheme(.dark)
}
#endif
