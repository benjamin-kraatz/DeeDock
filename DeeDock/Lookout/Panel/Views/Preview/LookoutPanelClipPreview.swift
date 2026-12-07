import SwiftUI

/// The preview of the selected clip (the mockup's clip `.pv`): its full text, or its picture and the text read in it,
/// where it came from, how long it's kept, why it matched, and its actions with their keys.
///
/// The full text and the text in a picture come from `detail` once read; until then the row's preview shows.
struct LookoutPanelClipPreview: View {
    let model: LookoutPanelModel
    let clip: ClipSummary
    let match: ClipMatch?
    let detail: ClipDetail?

    @Environment(\.colorScheme) private var scheme

    /// The picture's height at most, so the start of "Text in picture" shows under it above the six actions.
    private static let pictureMaxHeight: CGFloat = 124

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        LookoutPanelPreviewColumn {
            LookoutPanelPreviewHeader(kind: kindTitle, color: style.clip, detail: LookoutPanelClipText.source(clip),
                                      when: LookoutPanelClipText.when(clip.copiedAt))
            if clip.kind == .picture {
                let size = LookoutPanelStyle.previewPictureSize(aspectRatio: aspectRatio,
                                                                maxHeight: Self.pictureMaxHeight)
                LookoutPanelClipPicture(url: clip.pictureURL ?? clip.thumbnailURL, fills: false, cornerRadius: 12,
                                        maxPixels: 720)
                    .frame(width: size.width, height: size.height)
                    .shadow(color: .black.opacity(0.2), radius: 9, y: 6)
                    .frame(maxWidth: .infinity)
                if let ocr = detail?.ocrText ?? clip.ocrPreview, !ocr.isEmpty {
                    LookoutPanelCaptionBlock(title: .lookoutPanelTextInPicture, text: ocr, terms: model.highlightTerms)
                }
            } else {
                LookoutPanelClipTextWell(text: detail?.text ?? clip.preview, terms: model.highlightTerms,
                                         monospaced: LookoutPanelClipText.looksLikeCode(clip.preview))
            }
            LookoutPanelDetailList(rows: detailRows)
            LookoutPanelWhyTags(meaning: match == .meaning || match == .both, words: match == .words || match == .both)
        } actions: {
            actions
        }
    }

    private var kindTitle: Text {
        switch clip.kind {
        case .text: Text(.lookoutPanelPreviewTextClip)
        case .picture: Text(.lookoutPanelPreviewPictureClip)
        case .files: Text(.lookoutPanelPreviewFilesClip)
        }
    }

    private var aspectRatio: CGFloat {
        guard let size = clip.pixelSize, size.height > 0 else { return 16 / 10 }
        return CGFloat(size.width) / CGFloat(size.height)
    }

    private var detailRows: [(title: Text, value: String)] {
        var rows: [(title: Text, value: String)] = [(Text(.lookoutPanelCopiedFrom), LookoutPanelClipText.source(clip))]
        switch clip.kind {
        case .picture:
            if let size = clip.pixelSize { rows.append((Text(.lookoutPanelSize), "\(size.width) × \(size.height)")) }
        case .text:
            rows.append((Text(.lookoutPanelLength), String(localized: .lookoutPanelCharacters(clip.length))))
        case .files:
            rows.append((Text(.lookoutPanelLength), LookoutPanelClipText.kind(clip)))
        }
        rows.append((Text(.lookoutPanelKept), keptText))
        return rows
    }

    private var keptText: String {
        if clip.isPinned { return String(localized: .lookoutPanelKeptPinned) }
        let retention = model.clipboard.settings.retention
        if retention == .untilRemoved { return String(localized: .lookoutPanelKeptUntilRemoved) }
        return String(localized: .lookoutPanelKeptFor(String(localized: retention.title)))
    }

    private var actions: some View {
        let item = LookoutPanelItem.clip(clip, match: match)
        return VStack(alignment: .leading, spacing: 4) {
            LookoutPanelActionButton(title: pasteTitle, symbol: "doc.on.clipboard", key: "↩", role: .primary) {
                model.paste(clip)
            }
            LookoutPanelActionButton(title: Text(.lookoutPanelCopy), symbol: "doc.on.doc", key: "⌘C") {
                model.copy(item)
            }
            LookoutPanelActionButton(
                title: Text(clip.kind == .picture ? .lookoutPanelSearchWithPicture : .lookoutPanelSearchWithThis),
                symbol: "magnifyingglass", key: "⌘↩") { model.searchWith(item) }
            if clip.kind == .picture {
                LookoutPanelActionButton(title: Text(.lookoutPanelSaveToDownloads), symbol: "arrow.down.to.line",
                                         key: "⌘S") { model.savePicture(clip) }
            }
            LookoutPanelActionButton(title: Text(clip.isPinned ? .lookoutPanelUnpin : .lookoutPanelPin),
                                     symbol: clip.isPinned ? "pin.slash" : "pin", key: "⌘P") { model.togglePin(clip) }
            LookoutPanelActionButton(title: Text(.lookoutPanelDelete), symbol: "trash", key: "⌘⌫", role: .danger) {
                model.delete(clip)
            }
        }
    }

    private var pasteTitle: Text {
        model.frontAppName.map { Text(.lookoutPanelPasteIn($0)) } ?? Text(.lookoutPanelPaste)
    }
}

/// A text clip's full text in a soft well (the mockup's `.full`), selectable. It scrolls past 116 pt (the mockup's
/// 170), about six lines: with that the details and the five actions under it fit the pane without scrolling.
private struct LookoutPanelClipTextWell: View {
    let text: String
    let terms: [String]
    let monospaced: Bool

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = LookoutPanelStyle(scheme)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        ScrollView {
            LookoutPanelMarkedText(text: text, terms: terms)
                .font(monospaced ? .system(size: 12, design: .monospaced) : .system(size: 13))
                .lineSpacing(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 13)
                .padding(.vertical, 12)
        }
        .scrollIndicators(.never)
        .frame(maxHeight: 116)
        .fixedSize(horizontal: false, vertical: true)
        .background(style.card, in: shape)
        .overlay { shape.strokeBorder(style.line, lineWidth: 0.5) }
    }
}
