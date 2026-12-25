import CoreGraphics
import Foundation
import Testing
@testable import DeeDock

@MainActor struct HubGeometryTests {
    private let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)

    private func anchor(dock: CGRect, edge: DockEdge = .bottom, visible: CGRect) -> HubAnchor {
        HubAnchor(tile: CGRect(x: dock.minX, y: dock.minY, width: 48, height: 48), dock: dock, edge: edge,
                  visibleFrame: visible)
    }

    @Test("By default the Hub sits above the dock, centered on it")
    func aboveTheDock() {
        let dock = CGRect(x: 500, y: 8, width: 900, height: 64)
        let frame = HubGeometry.defaultFrame(anchor: anchor(dock: dock, visible: screen))
        #expect(frame.size == HubStyle.defaultSize)
        #expect(frame.midX == dock.midX && frame.minY == dock.maxY + HubStyle.dockGap)
    }

    @Test("Docks on the other edges push the Hub away from their edge")
    func otherEdges() {
        let left = CGRect(x: 8, y: 200, width: 64, height: 600)
        #expect(HubGeometry.defaultFrame(anchor: anchor(dock: left, edge: .left, visible: screen)).minX
            == left.maxX + HubStyle.dockGap)
        let right = CGRect(x: 1848, y: 200, width: 64, height: 600)
        #expect(HubGeometry.defaultFrame(anchor: anchor(dock: right, edge: .right, visible: screen)).maxX
            == right.minX - HubStyle.dockGap)
        let top = CGRect(x: 500, y: 1008, width: 900, height: 64)
        #expect(HubGeometry.defaultFrame(anchor: anchor(dock: top, edge: .top, visible: screen)).maxY
            == top.minY - HubStyle.dockGap)
    }

    @Test("A small display at a negative origin shrinks the Hub into the room above the dock")
    func smallDisplay() {
        let visible = CGRect(x: -1280, y: -720, width: 1024, height: 640)
        let dock = CGRect(x: -1200, y: -712, width: 400, height: 56)
        let frame = HubGeometry.defaultFrame(anchor: anchor(dock: dock, visible: visible))
        #expect(visible.insetBy(dx: HubStyle.screenMargin, dy: HubStyle.screenMargin).contains(frame))
        #expect(frame.minY == dock.maxY + HubStyle.dockGap)
        #expect(frame.height < HubStyle.defaultSize.height && frame.height >= HubStyle.minimumSize.height)
    }

    @Test("A remembered place follows its display when displays are rearranged, and waits while it is unplugged")
    func rememberedPlace() throws {
        let main = HubDisplay(id: "display.main", frame: screen, visibleFrame: screen)
        var side = HubDisplay(id: "display.side", frame: CGRect(x: 1920, y: 0, width: 1920, height: 1080),
                              visibleFrame: CGRect(x: 1920, y: 0, width: 1920, height: 1055))
        let left = CGRect(x: 2100, y: 200, width: 1000, height: 600)
        #expect(HubGeometry.display(showing: left, in: [main, side]) == side)
        let placement = HubWindowPlacement(frame: left, on: side)
        #expect(HubGeometry.frame(for: placement, displays: [main, side]) == left)
        side.frame.origin.x = -1920
        side.visibleFrame.origin.x = -1920
        #expect(HubGeometry.frame(for: placement, displays: [main, side]) == left.offsetBy(dx: -3840, dy: 0))
        #expect(HubGeometry.frame(for: placement, displays: [main]) == nil)
    }

    @Test("A remembered place that no longer fits its display is moved and resized to fit")
    func rememberedPlaceClamped() throws {
        let display = HubDisplay(id: "display.main", frame: screen, visibleFrame: screen)
        let placement = HubWindowPlacement(frame: CGRect(x: 1700, y: 900, width: 400, height: 3000), on: display)
        let frame = try #require(HubGeometry.frame(for: placement, displays: [display]))
        #expect(screen.contains(frame))
        #expect(frame.width == HubStyle.minimumSize.width && frame.height == screen.height)
    }

    @Test("Hub preferences keep placements per dock, drop temporary displays, and read older values")
    func preferencesRoundTrip() throws {
        let defaults = try #require(UserDefaults(suiteName: "HubGeometryTests.\(UUID().uuidString)"))
        #expect(HubShellPreferences.load(from: defaults) == HubShellPreferences())
        let frame = CGRect(x: 100, y: 40, width: 1000, height: 620)
        let side = HubDisplay(id: "display.side", frame: screen, visibleFrame: screen)
        var preferences = HubShellPreferences()
        preferences.lastTab = .files
        preferences.remember(frame, on: side, openedFrom: "display.main")
        #expect(Set(preferences.placements.keys) == ["display.main", "display.side"])
        preferences.save(to: defaults)
        #expect(HubShellPreferences.load(from: defaults) == preferences)
        var temporary = preferences
        temporary.remember(frame, on: side, openedFrom: "session.1")
        temporary.save(to: defaults)
        #expect(HubShellPreferences.load(from: defaults) == preferences)
        defaults.set(Data("{\"lastTab\":\"files\",\"detached\":true,\"detachedFrame\":[[1,2],[3,4]]}".utf8),
                     forKey: HubShellPreferences.defaultsKey)
        #expect(HubShellPreferences.load(from: defaults).lastTab == .files)
        #expect(HubShellPreferences.load(from: defaults).placements.isEmpty)
    }

    @Test("Dock settings saved with the retired launcher style still decode")
    func retiredLauncherStyle() throws {
        var object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(DockSettings.defaults)) as? [String: Any])
        object["launcherStyle"] = "compact"
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(DockSettings.self, from: legacy)
        #expect(decoded.iconSize == DockSettings.defaults.iconSize)
        #expect(decoded.launcherLineIcons == DockSettings.defaults.launcherLineIcons)
        let overrides = try JSONDecoder().decode(DockSettingsOverrides.self, from: Data("{\"launcherStyle\":\"full\",\"iconSize\":40}".utf8))
        #expect(overrides.iconSize == 40)
    }
}
