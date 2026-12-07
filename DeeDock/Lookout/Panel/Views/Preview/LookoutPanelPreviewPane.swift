import SwiftUI

/// The panel's right column (the mockup's `.pv`): the selected clip or file, or a quiet line when nothing is
/// selected ("Files only…" while Clipboard is off). It reads the selected clip's full text as the selection changes.
struct LookoutPanelPreviewPane: View {
    let model: LookoutPanelModel

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let _ = LookoutPanelPerf.countBody(.preview)
        let selection = model.selectedItem
        Group {
            switch selection {
            case .clip(let clip, let match)?:
                LookoutPanelClipPreview(model: model, clip: clip, match: match,
                                        detail: model.selectedDetail?.id == clip.id ? model.selectedDetail : nil)
            case .name(let file)?:
                LookoutPanelFilePreview(model: model, item: .name(file), file: file)
            case .lookout(let hit)?:
                LookoutPanelFilePreview(model: model, item: .lookout(hit), file: hit.fileItem)
            case nil:
                Text(model.clipboardState.isOn ? .lookoutPanelNothingSelected : .lookoutPanelFilesOnly)
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // Each preview lays itself out in a `LookoutPanelPreviewColumn`: its actions at the bottom (the mockup's
        // `margin-top: auto`), what's above them scrolling when it's too tall.
        .padding(.horizontal, LookoutPanelStyle.previewPadding)
        .padding(.top, LookoutPanelStyle.previewPadding)
        .padding(.bottom, 14)
        .frame(width: LookoutPanelStyle.previewWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .clipped()
        .background(LookoutPanelStyle(scheme).side)
        .overlay(alignment: .leading) { Rectangle().fill(LookoutPanelStyle(scheme).line).frame(width: 0.5) }
        .task(id: selection?.id) { model.loadSelectedDetail() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.lookoutPanelPreviewLabel))
    }
}
