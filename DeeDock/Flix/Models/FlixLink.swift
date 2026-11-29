import Foundation

/// A web page Flix Files kept as an item.
///
/// Flix Files (removed) recorded links from drops, **Save this page**, and its web link tracking.
/// Nothing records new ones; this type stays so histories it saved still decode, and Flix Pick
/// skips link rows. Only the URL, the title, and the browser that showed it were ever kept.
nonisolated struct FlixLink: Codable, Hashable, Sendable {
    /// The page address, with tracking and session parameters already removed by whoever recorded it.
    var url: URL
    /// The page title when known; rows fall back to the host.
    var title: String?
    /// The browser the page was seen in, so reopening uses the same one. Nil opens the default browser.
    var browserBundleIdentifier: String?

    /// The host without a leading `www.`, for the event line and the monogram.
    var host: String {
        let host = url.host(percentEncoded: false) ?? url.absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
