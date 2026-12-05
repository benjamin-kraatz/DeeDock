import SwiftUI

/// The panel's right column (the mockup's `.pv`): the selected clip or file, or a quiet line when nothing is
/// selected ("Files only…" while Clipboard is off). It reads the selected clip's full text as the selection changes.
struct LookoutPanelPreviewPane: View {
    let model: LookoutPanelModel

    @Environment(\.colorScheme) private var scheme

    var body: some View {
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
        // The actions sit at the bottom (the mockup's `margin-top: auto`): the column fills the height and each
        // preview ends with a spacer above its actions. The text well and the picture are capped, so it fits.
        .padding(.horizontal, 18)
        .padding(.top, 18)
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
