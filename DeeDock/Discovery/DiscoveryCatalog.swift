import Foundation

/// A local recipe owns its signal threshold, calm interval, copy, destination, and snooze policy.
struct DiscoveryProposal: Identifiable {
    enum Signal: Hashable {
        /// Recorded once when Discovery starts. Announces a feature on the first launch that has
        /// it, and again on later launches until it is used, dismissed, or still snoozed.
        case launched
    }
    enum Destination: String { case notificationFeed, islands, robi, harbor, flix, groupedTileMenus }
    /// What the callout still has to do after its destination handled the click.
    enum FollowUp { case none, openSettings }
    let id: String
    let signal: Signal
    let threshold: Int
    let calmInterval: TimeInterval
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let action: LocalizedStringResource
    let destination: Destination
    let snoozeInterval: TimeInterval
    /// The SF Symbol drawn in the callout's tile.
    var symbol = "sparkles"

    static let catalog: [Self] = [
        // Waits a minute after launch, so the announcement never lands on top of start-up.
        Self(id: "notificationFeed", signal: .launched, threshold: 1, calmInterval: 60,
             title: .discoveryNotificationFeedTitle, message: .discoveryNotificationFeedMessage,
             action: .discoveryNotificationFeedTurnOn, destination: .notificationFeed, snoozeInterval: 86_400,
             symbol: "bell.badge.fill"),
        // Announces DOKK Islands, which stay opt-in. Queued behind the feed's announcement.
        Self(id: "islands", signal: .launched, threshold: 1, calmInterval: 90,
             title: .discoveryIslandsTitle, message: .discoveryIslandsMessage,
             action: .discoveryIslandsTurnOn, destination: .islands, snoozeInterval: 86_400,
             symbol: "rectangle.split.3x1.fill"),
        // Announces Robi on the focused window, which stays opt-in. Queued behind Islands.
        Self(id: "robi", signal: .launched, threshold: 1, calmInterval: 120,
             title: .discoveryRobiTitle, message: .discoveryRobiMessage,
             action: .discoveryRobiTurnOn, destination: .robi, snoozeInterval: 86_400,
             symbol: "face.smiling.inverse"),
        // Announces that Shift-Command-Space opens Radar now that Find a Window is gone. Queued
        // behind Robi. Opening Radar any way records use, so people who already found it never see this.
        Self(id: "harbor", signal: .launched, threshold: 1, calmInterval: 150,
             title: .discoveryHarborTitle, message: .discoveryHarborMessage,
             action: .discoveryHarborOpen, destination: .harbor, snoozeInterval: 86_400,
             symbol: "rectangle.3.group.fill"),
        // Announces Flix Files, on by default, which a person may not notice in the dock. Queued behind
        // Radar. Opening Flix Files any way records use, so people who found it never see this.
        Self(id: "flix", signal: .launched, threshold: 1, calmInterval: 180,
             title: .discoveryFlixTitle, message: .discoveryFlixMessage,
             action: .discoveryFlixOpen, destination: .flix, snoozeInterval: 86_400,
             symbol: "tray.full.fill"),
        // Tells updating users that app tile menus are grouped now, and where the old list went.
        // Queued behind Flix Files. New installs never had the old menu, and people who turned the
        // grouping off have decided, so both record use up front. **Got It** records use as well.
        Self(id: "groupedTileMenus", signal: .launched, threshold: 1, calmInterval: 210,
             title: .discoveryGroupedTileMenusTitle, message: .discoveryGroupedTileMenusMessage,
             action: .discoveryGroupedTileMenusGotIt, destination: .groupedTileMenus, snoozeInterval: 86_400,
             symbol: "list.bullet.indent"),
    ]
}
