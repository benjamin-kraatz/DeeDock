import SwiftUI

/// The panel's top row (the mockup's `.qrow`): the magnifier, the "Search with this" chip, the search field, and
/// Clipboard's status. The field takes the keyboard whenever the model asks (`focusRequest`): on open, after a chip
/// comes or goes, after a suggestion.
struct LookoutPanelQueryRow: View {
    @Bindable var model: LookoutPanelModel

    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .frame(width: 20, height: 20)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            if let chip = model.chip {
                LookoutPanelQueryChip(chip: chip, remove: model.removeChip)
                    .transition(LookoutPanelMotion.popTransition(reduceMotion: model.reduceMotion))
            }
            TextField(text: $model.query, prompt: placeholder) {
                Text(.lookoutPanelSearchLabel)
            }
            .textFieldStyle(.plain)
            .font(.system(size: 21, weight: .light))
            .focused($focused)
            LookoutPanelStatusPill(state: model.clipboardState, isAdding: model.clipboard.isAddingClip,
                                   reduceMotion: model.reduceMotion)
        }
        .padding(.leading, 20)
        .padding(.trailing, 16)
        .frame(height: LookoutPanelStyle.queryRowHeight)
        .animation(LookoutPanelMotion.pop(reduceMotion: model.reduceMotion), value: model.chip)
        // The status pill changes its words and width; the field gives or takes the room smoothly.
        .animation(LookoutPanelMotion.status(reduceMotion: model.reduceMotion), value: model.clipboardState)
        .animation(LookoutPanelMotion.status(reduceMotion: model.reduceMotion), value: model.clipboard.isAddingClip)
        .onChange(of: model.focusRequest, initial: true) { focused = true }
    }

    /// Nothing beside a chip; otherwise what can be searched. The empty prompt is explicit: without one the field
    /// would show its label ("Search Lookout") as the placeholder.
    private var placeholder: Text {
        guard model.chip == nil else { return Text(verbatim: "") }
        return Text(model.clipboardState.isOn ? .lookoutPanelPlaceholderClipsAndFiles : .lookoutPanelPlaceholderFiles)
    }
}
