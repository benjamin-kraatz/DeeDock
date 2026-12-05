import SwiftUI

/// The panel's left column (the mockup's `.res`): the answer slot, the Clipboard promo while Clipboard is off, the
/// sections, and the suggestions under an empty query. The selection highlight glides between rows (one matched
/// geometry), and the list scrolls just enough to keep the selected row in view.
struct LookoutPanelResultList: View {
    let model: LookoutPanelModel

    @Namespace private var highlight

    var body: some View {
        let content = model.content
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    LookoutPanelAnswerSlot(model: model)
                    if content.showsClipboardPromo {
                        LookoutPanelClipboardPromo { model.showsOptInSheet = true }
                    }
                    ForEach(content.sections) { section in
                        LookoutPanelSectionView(model: model, section: section, skippedPrivate: content.skippedPrivate,
                                                highlight: highlight)
                    }
                    if content.showsSuggestions {
                        LookoutPanelSuggestions(run: model.runSuggestion)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 4)
                .padding(.bottom, 14)
                .animation(LookoutPanelMotion.selection(reduceMotion: model.reduceMotion), value: model.selectedItem?.id)
            }
            .scrollIndicators(.never)
            .onChange(of: model.selectedItem?.id) { _, id in
                guard let id else { return }
                proxy.scrollTo(id)
            }
            .onChange(of: content.sections.map { $0.strong.map(\.id) }) { model.resultsDidChange() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.lookoutPanelResultsLabel))
    }
}
