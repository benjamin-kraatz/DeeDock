#if DEBUG
import SwiftUI

/// The panel at its window size (the glass plus its shadow margin).
private struct LookoutPanelPreviewFrame: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(width: LookoutPanelGeometry.panelSize.width + LookoutPanelGeometry.shadowMargin * 2,
                   height: LookoutPanelGeometry.panelSize.height + LookoutPanelGeometry.shadowMargin * 2)
            .environment(\.hubFilesIconSource, .typeOnly)
    }
}

private extension View {
    func lookoutPanelPreviewFrame() -> some View { modifier(LookoutPanelPreviewFrame()) }
}

private var pausedSettings: ClipboardSettings {
    var settings = ClipboardSettings.previewOn
    settings.isPaused = true
    return settings
}

#Preview("Panel · recent clips") {
    LookoutPanelView(model: .preview(skipped: 1))
        .lookoutPanelPreviewFrame()
}

#Preview("Panel · recent clips, paused, dark") {
    LookoutPanelView(model: .preview(settings: pausedSettings))
        .lookoutPanelPreviewFrame()
        .preferredColorScheme(.dark)
}

#Preview("Panel · Clipboard off") {
    LookoutPanelView(model: .preview(settings: ClipboardSettings()))
        .lookoutPanelPreviewFrame()
}

#Preview("Panel · Clipboard off, results, German") {
    LookoutPanelView(model: .preview(settings: ClipboardSettings()) { model in
        model.showPreviewResults()
        model.clipResults = .empty
    })
    .lookoutPanelPreviewFrame()
    .environment(\.locale, Locale(identifier: "de"))
}

#Preview("Panel · all sections") {
    LookoutPanelView(model: .preview { $0.showPreviewResults() })
        .lookoutPanelPreviewFrame()
}

#Preview("Panel · all sections, German, dark") {
    LookoutPanelView(model: .preview { $0.showPreviewResults() })
        .lookoutPanelPreviewFrame()
        .environment(\.locale, Locale(identifier: "de"))
        .preferredColorScheme(.dark)
}

#Preview("Panel · picture clip selected") {
    LookoutPanelView(model: .preview { $0.selectedID = .clip(LookoutPanelPreviewData.chart.id) })
        .lookoutPanelPreviewFrame()
}

#Preview("Panel · file selected, dark") {
    LookoutPanelView(model: .preview { model in
        model.showPreviewResults()
        model.selectedID = .file(LookoutPanelPreviewData.floorPlan.path)
    })
    .lookoutPanelPreviewFrame()
    .preferredColorScheme(.dark)
}

#Preview("Panel · opt-in sheet") {
    LookoutPanelView(model: .preview(settings: ClipboardSettings()) { $0.showsOptInSheet = true })
        .lookoutPanelPreviewFrame()
}

#Preview("Panel · opt-in sheet, German, dark") {
    LookoutPanelView(model: .preview(settings: ClipboardSettings()) { $0.showsOptInSheet = true })
        .lookoutPanelPreviewFrame()
        .environment(\.locale, Locale(identifier: "de"))
        .preferredColorScheme(.dark)
}

#Preview("Panel · Reduce Transparency") {
    LookoutPanelView(model: .preview { model in
        model.reduceTransparency = true
        model.selectedID = .clip(LookoutPanelPreviewData.address.id)
    })
    .lookoutPanelPreviewFrame()
}
#endif
