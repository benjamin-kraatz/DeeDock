import SwiftUI

/// A small tag in a row's detail line (the mockup's `.tag`): "meaning", "words", "Pinned", "Adding…".
struct LookoutPanelTag: View {
    enum Kind {
        case meaning, words, pinned, adding
    }

    let kind: Kind
    var reduceMotion = false

    @Environment(\.colorScheme) private var scheme
    @State private var dim = false

    var body: some View {
        Text(title)
            .font(.system(size: 10))
            .foregroundStyle(colors.text)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(colors.fill, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .opacity(kind == .adding && dim ? 0.45 : 1)
            .fixedSize()
            .onAppear {
                guard kind == .adding, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { dim = true }
            }
    }

    private var title: LocalizedStringResource {
        switch kind {
        case .meaning: .lookoutPanelTagMeaning
        case .words: .lookoutPanelTagWords
        case .pinned: .lookoutPanelTagPinned
        case .adding: .lookoutPanelTagAdding
        }
    }

    private var colors: (text: Color, fill: Color) {
        let look = LookoutTheme(scheme), style = LookoutPanelStyle(scheme)
        return switch kind {
        case .meaning, .adding: (look.accent, look.accentSoft)
        case .words: (look.markText, look.mark)
        case .pinned: (style.clip, style.clipSoft)
        }
    }
}
