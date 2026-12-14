import CoreGraphics
import Foundation
import Testing
@testable import DeeDock

struct HubWindowsGroupingTests {
    private let safari = HubRunningAppSnapshot(id: "com.apple.Safari", name: "Safari", processIdentifier: 10, isHidden: false, isActive: true)
    private let notes = HubRunningAppSnapshot(id: "com.apple.Notes", name: "Notizen", processIdentifier: 20, isHidden: false, isActive: false)
    private let music = HubRunningAppSnapshot(id: "com.apple.Music", name: "Musik", processIdentifier: 30, isHidden: true, isActive: false)

    private func window(_ app: HubRunningAppSnapshot, _ title: String?, order: Int, state: HubWindowState = .visible,
                        capture: CGWindowID? = nil, frame: CGRect = CGRect(x: 0, y: 0, width: 800, height: 500)) -> HubDiscoveredWindow {
        HubDiscoveredWindow(id: UUID(), appID: app.id, processIdentifier: app.processIdentifier, title: title, frame: frame,
                            state: state, token: nil, captureID: capture, stackOrder: order)
    }

    @Test("Apps follow their frontmost on-screen window; apps with only tucked windows come last in running order")
    func appOrder() {
        let groups = HubWindowsGrouping.groups(
            windows: [window(music, "Album", order: 9, state: .hidden), window(notes, "List", order: 1),
                      window(safari, "Docs", order: 3), window(safari, "Home", order: 0)],
            apps: [safari, notes, music])
        #expect(groups.map(\.id) == [safari.id, notes.id, music.id])
        #expect(groups[0].windows.map(\.window.title) == ["Home", "Docs"])
        #expect(groups[2].name == "Musik")
    }

    @Test("Inside a group, on-screen windows come first, then minimized, then hidden")
    func windowOrder() {
        let groups = HubWindowsGrouping.groups(
            windows: [window(safari, "Min", order: 0, state: .minimized), window(safari, "Back", order: 5),
                      window(safari, "Front", order: 2)],
            apps: [safari])
        #expect(groups[0].windows.map(\.window.title) == ["Front", "Back", "Min"])
    }

    @Test("Windows of apps that are not running regular apps are dropped")
    func unknownApp() {
        let stranger = HubRunningAppSnapshot(id: "x", name: "X", processIdentifier: 99, isHidden: false, isActive: false)
        let groups = HubWindowsGrouping.groups(windows: [window(stranger, "Panel", order: 0)], apps: [safari])
        #expect(groups.isEmpty)
    }

    @Test("Stable IDs survive rediscovery and stay unique for identical untitled windows")
    func stableIDs() {
        let first = HubWindowsGrouping.groups(windows: [window(safari, "A", order: 0, capture: 42)], apps: [safari])
        let second = HubWindowsGrouping.groups(windows: [window(safari, "A", order: 3, capture: 42)], apps: [safari])
        #expect(first[0].windows[0].id == second[0].windows[0].id)

        let twins = HubWindowsGrouping.groups(windows: [window(safari, nil, order: 0), window(safari, nil, order: 1)],
                                              apps: [safari])
        let ids = twins[0].windows.map(\.id)
        #expect(Set(ids).count == 2)
    }

    @Test("Every query word must match the title or app name, ignoring case and diacritics")
    func filterWords() {
        let groups = HubWindowsGrouping.groups(
            windows: [window(safari, "Apple Developer", order: 0), window(safari, "Café menu", order: 1),
                      window(notes, "Groceries", order: 2)],
            apps: [safari, notes])
        #expect(HubWindowsGrouping.filter(groups, query: "  ").map(\.id) == [safari.id, notes.id])
        let cafe = HubWindowsGrouping.filter(groups, query: "safari CAFE")
        #expect(cafe.map(\.id) == [safari.id])
        #expect(cafe[0].windows.map(\.window.title) == ["Café menu"])
        #expect(HubWindowsGrouping.filter(groups, query: "notizen")[0].windows.count == 1)
        #expect(HubWindowsGrouping.filter(groups, query: "nothing").isEmpty)
    }
}

struct HubWindowsNavigationTests {
    private let order = ["a", "b", "c", "d"]
    // a b c on the first line, d below a.
    private let frames: [String: CGRect] = [
        "a": CGRect(x: 0, y: 0, width: 200, height: 150), "b": CGRect(x: 212, y: 0, width: 200, height: 150),
        "c": CGRect(x: 424, y: 0, width: 200, height: 150), "d": CGRect(x: 0, y: 200, width: 200, height: 150),
    ]

    @Test("The first arrow selects the first card")
    func firstSelection() {
        #expect(HubWindowsNavigation.next(from: nil, direction: .down, order: order, frames: frames) == "a")
        #expect(HubWindowsNavigation.next(from: "gone", direction: .right, order: order, frames: frames) == "a")
        #expect(HubWindowsNavigation.next(from: nil, direction: .right, order: [], frames: [:]) == nil)
    }

    @Test("Left and right follow reading order and stop at the ends")
    func horizontal() {
        #expect(HubWindowsNavigation.next(from: "c", direction: .right, order: order, frames: frames) == "d")
        #expect(HubWindowsNavigation.next(from: "d", direction: .right, order: order, frames: frames) == "d")
        #expect(HubWindowsNavigation.next(from: "a", direction: .left, order: order, frames: frames) == "a")
    }

    @Test("Up and down pick the nearest card on the next line, or stay put")
    func vertical() {
        #expect(HubWindowsNavigation.next(from: "b", direction: .down, order: order, frames: frames) == "d")
        #expect(HubWindowsNavigation.next(from: "d", direction: .up, order: order, frames: frames) == "a")
        #expect(HubWindowsNavigation.next(from: "a", direction: .up, order: order, frames: frames) == "a")
    }
}

@MainActor
struct HubWindowsCaptureBudgetTests {
    @Test("A large window is captured just big enough to fill a lifted card")
    func largeWindow() {
        let pixels = HubWindowsModel.capturePixels(for: CGSize(width: 2000, height: 1000), scale: 2)
        // The card's height ratio wins for a wide window: 124 × 1.1 × 2 ≈ 273 pixels tall.
        #expect(pixels.height == 273)
        #expect(pixels.width >= HubWindowCardMetrics.thumbnailSize.width * 1.1 * 2)
    }

    @Test("A small window is never upscaled")
    func smallWindow() {
        let pixels = HubWindowsModel.capturePixels(for: CGSize(width: 120, height: 80), scale: 2)
        #expect(pixels == CGSize(width: 240, height: 160))
    }
}

struct HubWindowDiscoveryProjectionTests {
    private let safari = HubRunningAppSnapshot(id: "com.apple.Safari", name: "Safari", processIdentifier: 10, isHidden: false, isActive: true)
    private let music = HubRunningAppSnapshot(id: "com.apple.Music", name: "Musik", processIdentifier: 20, isHidden: true, isActive: false)
    private let session = UUID()

    private func summary(_ pid: pid_t, _ frame: CGRect, title: String? = nil, minimized: Bool = false) -> ApplicationWindowSummary {
        ApplicationWindowSummary(token: ApplicationWindowToken(sessionID: session, id: UUID()), processIdentifier: pid,
                                 title: title, frame: frame, isMinimized: minimized, isMain: false)
    }

    @Test("A window with no on-screen partner is on another Space and is left out")
    func otherSpace() {
        let here = CGRect(x: 100, y: 100, width: 800, height: 500)
        let elsewhere = CGRect(x: 300, y: 200, width: 700, height: 400)
        let windows = HubWindowDiscoveryProjection.windows(
            apps: [safari], accessibility: [summary(10, here, title: "A"), summary(10, elsewhere, title: "B")],
            screen: [HubScreenWindow(number: 7, processIdentifier: 10, frame: here, title: "A")], capturable: [7])
        #expect(windows.map(\.title) == ["A"])
        #expect(windows[0].captureID == 7)
        #expect(windows[0].state == .visible)
    }

    @Test("Minimized windows and hidden apps are kept even though they are off screen")
    func tucked() {
        let frame = CGRect(x: 100, y: 100, width: 800, height: 500)
        let windows = HubWindowDiscoveryProjection.windows(
            apps: [safari, music], accessibility: [summary(10, frame, minimized: true), summary(20, frame)],
            screen: [], capturable: [])
        #expect(windows.map(\.state) == [.minimized, .hidden])
        #expect(windows.allSatisfy { $0.captureID == nil && $0.token != nil })
    }

    @Test("Two identical untitled windows are shown but neither gets a thumbnail")
    func ambiguous() {
        let frame = CGRect(x: 0, y: 0, width: 600, height: 400)
        let windows = HubWindowDiscoveryProjection.windows(
            apps: [safari], accessibility: [summary(10, frame)],
            screen: [HubScreenWindow(number: 1, processIdentifier: 10, frame: frame),
                     HubScreenWindow(number: 2, processIdentifier: 10, frame: frame)], capturable: [1, 2])
        #expect(windows.count == 1)
        #expect(windows[0].captureID == nil)
    }

    @Test("Without Screen Recording no window gets a thumbnail")
    func noScreenRecording() {
        let frame = CGRect(x: 0, y: 0, width: 600, height: 400)
        let windows = HubWindowDiscoveryProjection.windows(
            apps: [safari], accessibility: [summary(10, frame)],
            screen: [HubScreenWindow(number: 1, processIdentifier: 10, frame: frame)], capturable: nil)
        #expect(windows.count == 1)
        #expect(windows[0].captureID == nil)
    }

    @Test("Without Accessibility the on-screen list supplies app-level cards in front-to-back order")
    func noAccessibility() {
        let windows = HubWindowDiscoveryProjection.windows(
            apps: [safari], accessibility: nil,
            screen: [HubScreenWindow(number: 5, processIdentifier: 10, frame: CGRect(x: 0, y: 0, width: 600, height: 400), title: "Front"),
                     HubScreenWindow(number: 6, processIdentifier: 99, frame: CGRect(x: 0, y: 0, width: 600, height: 400)),
                     HubScreenWindow(number: 8, processIdentifier: 10, frame: CGRect(x: 0, y: 0, width: 20, height: 20)),
                     HubScreenWindow(number: 9, processIdentifier: 10, frame: CGRect(x: 50, y: 50, width: 500, height: 300), title: "Back")],
            capturable: [5, 9])
        #expect(windows.map(\.title) == ["Front", "Back"])
        #expect(windows.allSatisfy { $0.token == nil })
        #expect(windows.map(\.stackOrder) == [0, 3])
    }
}
