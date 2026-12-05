import SwiftUI

/// Clipboard's card in Lookout's Settings: the switch, a row with "Try Again" when deleting the clips failed, and
/// while it's on, a note when macOS won't let DOKK read copies, pause, how long clips are kept, how many there are and their size, and "Delete All Clips".
///
/// Turning Clipboard off deletes its clips, so the switch asks first when there are any. Clipboard doesn't need
/// Lookout's file search to be set up: without the model, clips are found by their words.
struct LookoutClipboardSettingsCard: View {
    let clipboard: LookoutClipboard

    @State private var confirmsTurnOff = false
    @State private var confirmsDeleteAll = false

    var body: some View {
        SettingsCard(title: .lookoutClipboardTitle) {
            SettingsToggleRow(title: .lookoutClipboardToggle, subtitle: .lookoutClipboardToggleDetail,
                              isOn: Binding(get: { clipboard.settings.isEnabled }, set: setEnabled))
            // On or off: a deletion that failed after turning off is still owed.
            if clipboard.wipeFailed {
                SettingsStatusRow(symbol: "exclamationmark.triangle", tint: LookoutTheme.failed,
                                  message: Text(.lookoutClipboardWipeFailed)) {
                    Button(.lookoutClipboardWipeTryAgain) { clipboard.retryPendingWipe() }
                        .controlSize(.small)
                }
            }
            if clipboard.settings.isEnabled {
                if let message = accessMessage {
                    SettingsStatusRow(symbol: "hand.raised", tint: LookoutTheme.paused, message: Text(message))
                }
                SettingsToggleRow(title: .lookoutClipboardPause, subtitle: .lookoutClipboardPauseDetail,
                                  isOn: Binding(get: { clipboard.settings.isPaused },
                                                set: { clipboard.setPaused($0) }))
                SettingsMenuRow(title: .lookoutClipboardRetention, subtitle: .lookoutClipboardRetentionDetail,
                                selection: Binding(get: { clipboard.settings.retention },
                                                   set: { clipboard.setRetention($0) })) {
                    ForEach(ClipboardSettings.Retention.allCases, id: \.self) { retention in
                        Text(retention.title).tag(retention)
                    }
                }
                SettingsRow(title: .lookoutClipboardKept) {
                    LookoutClipboardStorageText(count: clipboard.clipCount, bytes: clipboard.storedBytes)
                }
                LookoutSettingsLinkRow(title: .lookoutClipboardDeleteAll, color: LookoutTheme.failed) {
                    confirmsDeleteAll = true
                }
                .disabled(clipboard.clipCount == 0)
            }
        }
        .alert(Text(.lookoutClipboardTurnOffConfirmTitle), isPresented: $confirmsTurnOff) {
            Button(.lookoutClipboardTurnOffConfirm, role: .destructive) {
                Task { await clipboard.setEnabled(false) }
            }
            Button(.lookoutClipboardCancel, role: .cancel) {}
        } message: {
            Text(.lookoutClipboardTurnOffConfirmMessage)
        }
        .alert(Text(.lookoutClipboardDeleteAllConfirmTitle), isPresented: $confirmsDeleteAll) {
            Button(.lookoutClipboardDeleteAllConfirm, role: .destructive) {
                Task { await clipboard.deleteAll() }
            }
            Button(.lookoutClipboardCancel, role: .cancel) {}
        } message: {
            Text(.lookoutClipboardDeleteAllConfirmMessage)
        }
    }

    /// Turning on happens at once; turning off asks first while there are clips to lose.
    private func setEnabled(_ enabled: Bool) {
        if !enabled, clipboard.clipCount > 0 {
            confirmsTurnOff = true
        } else {
            Task { await clipboard.setEnabled(enabled) }
        }
    }

    private var accessMessage: LocalizedStringResource? {
        switch clipboard.access {
        case .allowed: nil
        case .asks: .lookoutClipboardAccessAsks
        case .denied: .lookoutClipboardAccessDenied
        }
    }
}

/// "12 clips · 3.4 MB": how many clips are kept and the space they take, the size once it's known.
private struct LookoutClipboardStorageText: View {
    let count: Int
    let bytes: Int64?

    var body: some View {
        HStack(spacing: 0) {
            Text(.lookoutClipboardClipCount(count))
            if let bytes {
                Text(verbatim: " · " + bytes.formatted(.byteCount(style: .file)))
            }
        }
        .foregroundStyle(.secondary)
        .monospacedDigit()
    }
}

#if DEBUG
#Preview("Clipboard · off") {
    LookoutClipboardSettingsCard(clipboard: .preview())
        .padding(SettingsMetrics.pageInset)
        .frame(width: 680)
}

#Preview("Clipboard · on, German") {
    LookoutClipboardSettingsCard(clipboard: .preview(settings: .previewOn, clipCount: 214, bytes: 38_400_000))
        .padding(SettingsMetrics.pageInset)
        .frame(width: 680)
        .environment(\.locale, Locale(identifier: "de"))
}

#Preview("Clipboard · access denied, dark") {
    LookoutClipboardSettingsCard(clipboard: .preview(settings: .previewOn, clipCount: 3, bytes: 120_000,
                                                     access: .denied))
        .padding(SettingsMetrics.pageInset)
        .frame(width: 680)
        .preferredColorScheme(.dark)
}

extension ClipboardSettings {
    /// Clipboard on, with Terminal listed but not excluded, as the mockup shows it.
    static var previewOn: ClipboardSettings {
        var settings = ClipboardSettings()
        settings.isEnabled = true
        settings.excludedApps.append(.init(bundleID: "com.apple.Terminal", name: "Terminal", isExcluded: false))
        return settings
    }
}
#endif
