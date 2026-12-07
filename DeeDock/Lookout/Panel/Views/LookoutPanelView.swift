import SwiftUI

/// The Lookout panel (the approved mockup `docs/mockups/lookout-clipboard-panel.html`): the field, the scope bar,
/// results beside the preview, the hints, and over them the opt-in sheet and the toast. Drawn on Liquid Glass inside
/// the window's shadow margin (`LookoutPanelGeometry`).
struct LookoutPanelView: View {
    let model: LookoutPanelModel

    var body: some View {
        let _ = LookoutPanelPerf.countBody(.root)
        let content = model.content
        VStack(spacing: 0) {
            LookoutPanelQueryRow(model: model)
            LookoutPanelScopeBar(scopes: LookoutPanelScope.available(clipboardOn: model.clipboardState.isOn),
                                 selected: model.scope, counts: content.counts, clipboard: model.clipboardState,
                                 retention: model.clipboard.settings.retention, reduceMotion: model.reduceMotion,
                                 select: model.setScope, togglePause: model.togglePause)
            HStack(spacing: 0) {
                LookoutPanelResultList(model: model)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                LookoutPanelPreviewPane(model: model)
            }
            .frame(maxHeight: .infinity)
            LookoutPanelHintsBar(selection: model.selectedItem, frontAppName: model.frontAppName,
                                 hasChip: model.chip != nil)
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                LookoutPanelToastView(toast: toast, undo: model.undoDelete)
                    .padding(.bottom, LookoutPanelStyle.hintsBarHeight + 14)
                    .transition(LookoutPanelMotion.popTransition(reduceMotion: model.reduceMotion))
            }
        }
        .overlay {
            if model.showsOptInSheet {
                ZStack {
                    Color.black.opacity(0.18)
                        .onTapGesture { model.showsOptInSheet = false }
                        .accessibilityHidden(true)
                    LookoutPanelOptInSheet(model: model)
                        .padding(12)
                        .transition(LookoutPanelMotion.popTransition(reduceMotion: model.reduceMotion))
                }
                .transition(.opacity)
            }
        }
        .animation(LookoutPanelMotion.pop(reduceMotion: model.reduceMotion), value: model.toast)
        .animation(LookoutPanelMotion.pop(reduceMotion: model.reduceMotion), value: model.showsOptInSheet)
        .onChange(of: model.clipboard.revision) { model.clipsDidChange() }
        .modifier(LookoutPanelGlass(phase: model.phase, reduceMotion: model.reduceMotion,
                                    reduceTransparency: model.reduceTransparency))
        .padding(LookoutPanelGeometry.shadowMargin)
    }
}
