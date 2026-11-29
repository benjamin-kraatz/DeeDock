import SwiftUI

/// Flix Pick's shared motion: hover feedback and the Reduce Motion crossfade. Flix Pick's own
/// springs live in `FlixPickMotion`.
///
/// Views read Reduce Motion themselves and pass it in; nothing here reads it.
enum FlixMotion {
    /// Hover and press feedback.
    static let hover = Animation.easeOut(duration: 0.12)
    /// What every motion becomes with Reduce Motion.
    static let fade = Animation.easeOut(duration: 0.15)
}
