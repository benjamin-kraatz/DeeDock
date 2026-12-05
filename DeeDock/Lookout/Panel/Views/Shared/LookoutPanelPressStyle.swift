import SwiftUI

/// The feel of the panel's own buttons (pills, chips, actions): the label as drawn, dimmed while pressed, so a click
/// answers before its action shows. The labels draw their own fills and hover.
struct LookoutPanelPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == LookoutPanelPressStyle {
    /// The Lookout panel's pressed feedback for buttons that draw their own background.
    static var lookoutPanelPress: LookoutPanelPressStyle { LookoutPanelPressStyle() }
}
