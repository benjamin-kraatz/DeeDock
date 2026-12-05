import SwiftUI

/// The message an action leaves at the bottom of the panel (the mockup's `.toast`), with Undo after a delete. It pops
/// in, and VoiceOver announces it.
struct LookoutPanelToastView: View {
    let toast: LookoutPanelToast
    let undo: (ClipID) -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        HStack(spacing: 12) {
            Text(verbatim: toast.message)
                .foregroundStyle(Color(white: 0.96))
                .fixedSize(horizontal: false, vertical: true)
            if let id = toast.undo {
                Button { undo(id) } label: {
                    Text(.lookoutPanelUndo)
                        .fontWeight(.semibold)
                        .foregroundStyle(LookoutPanelStyle.toastLink)
                }
                .buttonStyle(.lookoutPanelPress)
            }
        }
        .font(.system(size: 12.5))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(LookoutPanelStyle(scheme).toast, in: shape)
        .overlay { shape.strokeBorder(.white.opacity(0.1), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.35), radius: 15, y: 10)
        // As wide as its words, up to 520 pt, where a long sentence wraps.
        .frame(maxWidth: 520)
        .accessibilityElement(children: .combine)
        .onAppear {
            AccessibilityNotification.Announcement(toast.message).post()
        }
    }
}
