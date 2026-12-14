import CoreGraphics
import Foundation

/// How the Hub's Windows tab can reach a window.
nonisolated enum HubWindowState: Equatable, Sendable {
    /// On screen in the current Space.
    case visible
    /// Minimized to the Dock; choosing it restores the window.
    case minimized
    /// Belongs to a hidden app; choosing it unhides the app.
    case hidden
}

/// One window discovered for the Hub's Windows tab. Native Accessibility and ScreenCaptureKit
/// handles stay inside ``HubWindowDiscoveryService``; this value only names them.
nonisolated struct HubDiscoveredWindow: Identifiable, Equatable, Sendable {
    let id: UUID
    /// The owning app's ``ApplicationReference/id`` form: bundle identifier, or bundle path.
    let appID: String
    let processIdentifier: pid_t
    let title: String?
    /// Global Quartz bounds in points: origin at the primary display's top-left corner, y down.
    /// AX, ScreenCaptureKit, and `CGWindowList` all report this space.
    let frame: CGRect
    let state: HubWindowState
    /// Exact Accessibility identity. Nil when Accessibility is off; such a card activates its app.
    let token: ApplicationWindowToken?
    /// Window-server number for the thumbnail. Nil when no single on-screen window matched.
    let captureID: CGWindowID?
    /// Front-to-back order across every discovered window; lower is nearer the front.
    let stackOrder: Int
}

/// A running regular app, captured on the main actor before window discovery runs.
nonisolated struct HubRunningAppSnapshot: Equatable, Sendable {
    let id: String
    let name: String
    let processIdentifier: pid_t
    let isHidden: Bool
    let isActive: Bool
}

/// Which window permissions were granted during discovery.
nonisolated struct HubWindowAccess: Equatable, Sendable {
    /// Accessibility: exact window raise, minimized windows, hidden-app windows.
    var windows: Bool
    /// Screen Recording: thumbnails and titles without Accessibility.
    var thumbnails: Bool
}

/// Everything one discovery pass found.
nonisolated struct HubWindowDiscovery: Equatable, Sendable {
    var windows: [HubDiscoveredWindow]
    var access: HubWindowAccess
    /// The service session holding these windows' handles; ending it releases them.
    var sessionID: UUID
}

/// One on-screen window from `CGWindowList`, which lists windows front to back. Owner and bounds
/// need no permission; titles come from ScreenCaptureKit when Screen Recording is granted.
nonisolated struct HubScreenWindow: Equatable, Sendable {
    let number: CGWindowID
    let processIdentifier: pid_t
    /// Global Quartz bounds in points.
    let frame: CGRect
    var title: String?
}
