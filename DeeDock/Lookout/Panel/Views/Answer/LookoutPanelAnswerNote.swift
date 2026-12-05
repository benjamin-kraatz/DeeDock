import SwiftUI

/// A quiet line in the answer's place (the mockup's `.anone`): "No answer in your clips and files. Results below." or
/// "Answers need Apple Intelligence. Showing results."
struct LookoutPanelAnswerNote: View {
    let text: LocalizedStringResource

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "info.circle")
                .font(.system(size: 11))
                .accessibilityHidden(true)
            Text(text)
        }
        .font(.system(size: 11.5))
        .foregroundStyle(.tertiary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 8, leading: 10, bottom: 2, trailing: 10))
        .accessibilityElement(children: .combine)
    }
}
