import SwiftUI

/// The panel's left column (the mockup's `.res`): the answer slot, the Clipboard promo while Clipboard is off, the
/// sections, and the suggestions under an empty query, in one lazy stack. The selection highlight glides between rows
/// (one matched geometry), and the list scrolls just enough to keep the selected row in view.
///
/// ## What animates
/// Three rules decide the list's animation, the innermost winning:
/// 1. The selection moved (↑/↓, a click, a source chip): the highlight glides.
/// 2. The results themselves changed (typing, a scope, a chip): nothing animates, so rows never drift while the
///    list is refilled, as the mockup redraws at once.
/// 3. Clipboard's own clips changed while the panel is at rest (a copy, a delete, Undo): rows slide to make room.
/// A fold is animated by whoever toggles it (`LookoutPanelSectionView`); it changes none of the three values.
struct LookoutPanelResultList: View {
    let model: LookoutPanelModel

    @Namespace private var highlight

    var body: some View {
        let _ = LookoutPanelPerf.countBody(.list)
        let content = model.content
        let reduceMotion = model.reduceMotion
        // Read once here and handed to the sections, so a row never asks the model whether it's the selected one.
        let selectedID = model.selectedItem?.id
        let terms = model.highlightTerms
        ScrollViewReader { proxy in
            ScrollView {
                // Lazy, so a search with forty results builds the dozen rows in view, not all of them, each time the
                // results or the selection change. The sections' rows are this stack's own children
                // (`LookoutPanelSectionView` adds no stack of its own), so the laziness reaches each row.
                LazyVStack(alignment: .leading, spacing: 0) {
                    LookoutPanelAnswerSlot(model: model)
                    if content.showsClipboardPromo {
                        LookoutPanelClipboardPromo { model.showsOptInSheet = true }
                    }
                    ForEach(content.sections) { section in
                        LookoutPanelSectionView(model: model, section: section, selectedID: selectedID, terms: terms,
                                                skippedPrivate: content.skippedPrivate, highlight: highlight)
                    }
                    if content.showsSuggestions {
                        LookoutPanelSuggestions(run: model.runSuggestion)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 4)
                .padding(.bottom, 14)
                .animation(model.phase == .shown ? LookoutPanelMotion.slide(reduceMotion: reduceMotion) : nil,
                           value: model.clipboard.recent.map(\.id))
                .transaction(value: Self.signature(content)) { $0.animation = nil }
                .animation(LookoutPanelMotion.selection(reduceMotion: reduceMotion), value: selectedID)
            }
            .scrollIndicators(.never)
            .onChange(of: selectedID) { _, id in
                model.perf.note("selection")
                guard let id else { return }
                proxy.scrollTo(id)
            }
            .onChange(of: content.sections.map { $0.strong.map(\.id) }) {
                model.perf.listDidChange()
                model.resultsDidChange()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.lookoutPanelResultsLabel))
    }

    /// Which rows the list holds, folded ones included, so opening a fold doesn't count as new results.
    private static func signature(_ content: LookoutPanelContent) -> [[LookoutPanelItemID]] {
        content.sections.map { ($0.strong + $0.weak).map(\.id) }
    }
}
