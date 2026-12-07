import SwiftUI

/// What "Files · by meaning" shows when it has no rows: Lookout's own "Set up Lookout" card before setup (the Hub's
/// `LookoutPromoCard`, which leads into onboarding), a line pointing to Settings while it's off, else "No files
/// match.".
struct LookoutPanelMeaningNote: View {
    let status: LookoutStatus
    let setUp: () -> Void

    var body: some View {
        switch status {
        case .notSetUp:
            LookoutPromoCard(onSetUpLookout: setUp)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
        case .off:
            LookoutPanelQuietLine(text: .lookoutPanelLookoutOff)
        default:
            LookoutPanelQuietLine(text: .lookoutPanelNoFiles)
        }
    }
}
