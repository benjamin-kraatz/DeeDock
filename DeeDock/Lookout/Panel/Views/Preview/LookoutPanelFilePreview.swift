import SwiftUI

/// The preview of the selected file (the mockup's file `.pv`): its picture or a large icon, its name, what matched
/// inside, why, and Open, Show in Finder, Find Similar and Copy.
struct LookoutPanelFilePreview: View {
    let model: LookoutPanelModel
    let item: LookoutPanelItem
    let file: HubFileItem

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LookoutPanelPreviewColumn {
            LookoutPanelPreviewHeader(kind: Text(.lookoutPanelPreviewFile), color: LookoutTheme(scheme).accent,
                                      detail: LookoutLocation.text(forParentOf: file.url.path, home: NSHomeDirectory()))
            if item.isPicture {
                LookoutPanelFilePicture(file: file, style: .preview)
            } else {
                HubFilesItemIcon(item: file, size: 72)
                    .frame(maxWidth: .infinity, minHeight: 110)
            }
            LookoutPanelMarkedText(text: file.name, terms: model.highlightTerms)
                .font(.system(size: 13.5, weight: .semibold))
                .lineLimit(2)
                .truncationMode(.middle)
                .fixedSize(horizontal: false, vertical: true)
            if case .lookout(let hit) = item, let text = hit.displayText, !text.isEmpty {
                LookoutPanelCaptionBlock(text: hit.excerpt ?? "", terms: model.highlightTerms, marked: hit.snippet)
            }
            LookoutPanelWhyTags(meaning: item.matchedMeaning, words: item.matchedWords)
        } actions: {
            VStack(alignment: .leading, spacing: 4) {
                LookoutPanelActionButton(title: Text(.lookoutPanelOpen), symbol: "arrow.up.forward.square", key: "↩",
                                         role: .primary) { model.open(item) }
                LookoutPanelActionButton(title: Text(.lookoutPanelShowInFinder), symbol: "folder", key: "⌘R") {
                    model.reveal(item)
                }
                LookoutPanelActionButton(title: Text(.lookoutPanelFindSimilar), symbol: "square.on.square", key: "⌘↩") {
                    model.searchWith(item)
                }
                LookoutPanelActionButton(title: Text(.lookoutPanelCopy), symbol: "doc.on.doc", key: "⌘C") {
                    model.copy(item)
                }
            }
        }
    }
}
