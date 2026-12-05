import SwiftUI

/// The preview of the selected file (the mockup's file `.pv`): its picture or a large icon, its name, what matched
/// inside, why, and Open, Show in Finder, Find Similar and Copy.
struct LookoutPanelFilePreview: View {
    let model: LookoutPanelModel
    let item: LookoutPanelItem
    let file: HubFileItem

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LookoutPanelPreviewHeader(kind: Text(.lookoutPanelPreviewFile), color: LookoutTheme(scheme).accent,
                                      detail: LookoutLocation.text(forParentOf: file.url.path, home: NSHomeDirectory()))
            Group {
                if item.isPicture {
                    LookoutThumbnail(item: file, kind: .picture, size: 200, cornerRadius: 12)
                } else {
                    HubFilesItemIcon(item: file, size: 72)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 110)
            Text(verbatim: file.name)
                .font(.system(size: 13.5, weight: .semibold))
                .lineLimit(2)
            if case .lookout(let hit) = item, let text = hit.displayText, !text.isEmpty {
                LookoutPanelCaptionBlock(text: hit.excerpt ?? "", terms: model.highlightTerms, marked: hit.snippet)
            }
            LookoutPanelWhyTags(meaning: item.matchedMeaning, words: item.matchedWords)
            Spacer(minLength: 0)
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
