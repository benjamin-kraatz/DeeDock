#if DEBUG
import SwiftUI

/// Made-up answers over `LookoutPanelPreviewData`'s address clip and moving checklist. No model runs: each preview
/// sets the card's phase directly.
@MainActor
private enum LookoutPanelAnswerPreviewData {
    static let address = LookoutPanelAnswerSource(
        id: .clip(LookoutPanelPreviewData.address.id), kind: .clip(.text), title: "Lindenstraße 14", appName: "Maps",
        text: LookoutPanelPreviewData.address.preview)
    static let movingList = LookoutPanelAnswerSource(
        id: .file(LookoutPanelPreviewData.movingList.path), kind: .file, title: "Moving checklist.md", appName: nil,
        text: "Hand over the keys at Lindenstraße 14 on 31 December")

    static let english = LookoutPanelAnswer(
        text: LookoutAnswerText(markdown: "The flat was at **Lindenstraße 14, 10969 Berlin**. You hand over the keys on 31 December."),
        sources: [address, movingList], quoteSource: 1)
    static let german = LookoutPanelAnswer(
        text: LookoutAnswerText(markdown: "Die Wohnung war in der **Lindenstraße 14, 10969 Berlin**."),
        sources: [address, movingList], quoteSource: 1)
    static let streaming = LookoutAnswerText(markdown: "The flat was at **Lindenstraße 14, 10969")

    /// A panel model with the "lindenstraße" results and the card at `phase`.
    static func model(_ phase: LookoutPanelAnswerPhase, language: LookoutAnswerLanguage = .english,
                      frontApp: String? = "TextEdit") -> LookoutPanelModel {
        .preview { model in
            model.showPreviewResults()
            model.frontAppName = frontApp
            model.answers.language = language
            model.answers.phase = phase
        }
    }
}

/// The slot at the result list's width, over the panel's glass.
private struct LookoutPanelAnswerPreview: View {
    let model: LookoutPanelModel

    var body: some View {
        LookoutPanelAnswerSlot(model: model)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(width: LookoutPanelGeometry.panelSize.width - LookoutPanelStyle.previewWidth, alignment: .top)
            .background(.regularMaterial)
    }
}

#Preview("Answer · reading") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.reading(sourceCount: 5)))
}

#Preview("Answer · reading, Reduce Motion, dark") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.reading(sourceCount: 1)).withReduceMotion())
        .preferredColorScheme(.dark)
}

#Preview("Answer · arriving") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.streaming(LookoutPanelAnswerPreviewData.streaming)))
}

#Preview("Answer · answered") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.answered(LookoutPanelAnswerPreviewData.english)))
}

#Preview("Answer · answered, dark") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.answered(LookoutPanelAnswerPreviewData.english)))
        .preferredColorScheme(.dark)
}

#Preview("Answer · answered, German question, dark") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.answered(LookoutPanelAnswerPreviewData.german),
                                                                         language: .german))
        .preferredColorScheme(.dark)
}

#Preview("Answer · answered, front app unknown") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.answered(LookoutPanelAnswerPreviewData.english),
                                                                         frontApp: nil))
}

#Preview("Answer · no answer") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.noAnswer))
}

#Preview("Answer · no answer, German question") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.noAnswer, language: .german))
}

#Preview("Answer · needs Apple Intelligence, dark") {
    LookoutPanelAnswerPreview(model: LookoutPanelAnswerPreviewData.model(.unavailable))
        .preferredColorScheme(.dark)
}

private extension LookoutPanelModel {
    /// The panel as it reads Reduce Motion from the workspace: a local flag, never the environment.
    func withReduceMotion() -> LookoutPanelModel {
        reduceMotion = true
        return self
    }
}
#endif
