import SwiftUI

/// The answer above the results (the mockup's `#ans`): nothing, the answer card (reading, arriving, answered), or a
/// quiet line ("No answer…", "Answers need Apple Intelligence…"). `LookoutPanelAnswers` decides which.
///
/// The card speaks the question's language: a German question gets German words on the card, whatever language DOKK
/// runs in, so the slot looks its words up in that locale.
struct LookoutPanelAnswerSlot: View {
    let model: LookoutPanelModel

    var body: some View {
        let answers = model.answers
        let reduceMotion = model.reduceMotion
        VStack(spacing: 0) {
            switch answers.phase {
            case .idle:
                EmptyView()
            case .noAnswer:
                LookoutPanelAnswerNote(text: .lookoutAnswerNone)
                    .transition(.opacity)
            case .unavailable:
                LookoutPanelAnswerNote(text: .lookoutAnswerUnavailable)
                    .transition(.opacity)
            case .reading, .streaming, .answered:
                LookoutPanelAnswerCard(phase: answers.phase, frontAppName: model.frontAppName,
                                       reduceMotion: reduceMotion,
                                       select: { model.select($0) }, copy: answers.copy,
                                       paste: { answers.paste() })
                    .transition(LookoutPanelAnswerMotion.cardTransition(reduceMotion: reduceMotion))
            }
        }
        .animation(LookoutPanelAnswerMotion.appear(reduceMotion: reduceMotion), value: Kind(answers.phase))
        .environment(\.locale, answers.language.locale)
    }

    /// What the slot holds, without the answer's text, so arriving words don't animate the slot.
    private enum Kind: Equatable {
        case none, note, card

        init(_ phase: LookoutPanelAnswerPhase) {
            switch phase {
            case .idle: self = .none
            case .noAnswer, .unavailable: self = .note
            case .reading, .streaming, .answered: self = .card
            }
        }
    }
}

/// The answer card's motion from the mockup: the card slides down 8 pt and fades in (`@keyframes slide`, 0.35 s);
/// its content cross-fades from reading to the answer. Fades only under Reduce Motion.
enum LookoutPanelAnswerMotion {
    static func appear(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.2, 0.9, 0.25, 1.1, duration: 0.35)
    }

    static func cardTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .offset(y: -8).combined(with: .opacity)
    }

    /// The slot changing what it shows or the answer growing, and the rows below it moving to make room. None under
    /// Reduce Motion: the rows move at once.
    static func layout(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .smooth(duration: 0.24)
    }

    /// Reading to answer, inside the card.
    static func content(reduceMotion: Bool) -> Animation {
        .easeOut(duration: reduceMotion ? 0.2 : 0.25)
    }
}
