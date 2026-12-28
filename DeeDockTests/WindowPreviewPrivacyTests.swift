import AppKit
import Testing
@testable import DeeDock

@MainActor
struct WindowPreviewPrivacyTests {
    @Test("Peek shows only cleared frames and requires a fresh reveal after switching windows")
    func revealThroughPeek() async throws {
        let peek = makePeek()
        let state = peek.state
        let safe = try await frame(.clear)
        let sensitive = try await frame(.sensitive)
        let first = state.cards[0], second = state.cards[1]
        #expect(first.thumbnail == nil)
        #expect(state.previewControl(for: first) == nil)
        state.applyPreview(safe, to: first)
        state.applyPreview(sensitive, to: second)
        #expect(state.cards[0].thumbnail != nil)
        #expect(state.cards[1].thumbnail == nil)
        #expect(state.revealedImage(for: state.cards[1]) == nil)

        let reveal = try #require(state.previewControl(for: state.cards[1]))
        reveal.action()
        #expect(state.selectedID == second.id)
        #expect(state.revealedImage(for: state.cards[1]) != nil)
        #expect(state.cards[1].thumbnail == nil) // History, split, and enlarged Peek still see no image.
        let hide = try #require(state.previewControl(for: state.cards[1]))
        #expect(hide.isRevealed)
        hide.action()
        #expect(state.revealedImage(for: state.cards[1]) == nil)
        #expect(state.previewControl(for: state.cards[1])?.isRevealed == false)
        reveal.action()
        state.select(by: 1)
        state.select(by: 1)
        #expect(state.revealedImage(for: state.cards[1]) == nil)
        reveal.action()
        state.hoverPreview(first.id)
        #expect(state.revealedImage(for: state.cards[1]) == nil)
        reveal.action()
        peek.close(returnFocus: false)
        reveal.action()
        #expect(state.cards.isEmpty)
    }

    @Test("Refreshing a clear preview hides it during inference and rejects a stale result or click")
    func refresh() async throws {
        let state = makePeek().state
        let old = state.cards[0]
        let safe = try await frame(.clear)
        let sensitive = try await frame(.sensitive)
        state.applyPreview(safe, to: old)
        #expect(state.cards[0].thumbnail != nil)

        let replacement = WindowPeekCard(window: old.window)
        state.cards[0] = replacement
        #expect(state.cards[0].thumbnail == nil)
        #expect(state.applyPreview(safe, to: old) == nil)
        state.applyPreview(sensitive, to: replacement)
        let reveal = try #require(state.previewControl(for: state.cards[0]))
        reveal.action()
        #expect(state.revealedImage(for: state.cards[0]) != nil)

        let oldHide = try #require(state.previewControl(for: state.cards[0]))
        let next = try await frame(.sensitive)
        state.applyPreview(next, to: replacement)
        reveal.action()
        #expect(state.revealedImage(for: state.cards[0]) == nil)
        let nextReveal = try #require(state.previewControl(for: state.cards[0]))
        nextReveal.action()
        oldHide.action()
        #expect(state.revealedImage(for: state.cards[0]) != nil)
    }

    @Test("Missing and failed inference leave the placeholder and offer no reveal")
    func unavailable() async throws {
        let state = makePeek().state
        let image = try image()
        let badModel = URL(filePath: "/dev/null")
        #expect(!state.cards[0].previewUnavailable)
        state.applyPreview(nil, to: state.cards[0])
        #expect(state.cards[0].previewUnavailable)
        for classifier in [CoreMLWindowPreviewClassifier(modelURL: nil), CoreMLWindowPreviewClassifier(modelURL: badModel)] {
            let failed = await ClassifiedWindowPreview.classify(image, using: classifier)
            #expect(failed.decision == .unavailable)
            state.applyPreview(failed, to: state.cards[0])
            #expect(state.cards[0].thumbnail == nil)
            #expect(state.cards[0].previewUnavailable)
            #expect(state.previewControl(for: state.cards[0]) == nil)
        }
    }

    @Test("A late inference result belongs to its original window and cannot repopulate a closed Peek")
    func delayedResult() async throws {
        let peek = makePeek()
        let state = peek.state
        let request = state.cards[0]
        let image = try image()
        let classifier = SuspendedPreviewClassifier()
        let task = Task { await ClassifiedWindowPreview.classify(image, using: classifier) }
        await classifier.waitForRequest()
        state.select(by: 1)
        #expect(state.cards.allSatisfy { $0.thumbnail == nil })
        await classifier.finish(.sensitive)
        let result = await task.value
        state.applyPreview(result, to: request)
        #expect(state.selectedID == state.cards[1].id)
        #expect(state.cards[1].preview == nil)
        #expect(state.revealedImage(for: state.cards[0]) == nil)
        peek.close(returnFocus: false)

        let reopened = makePeek().state
        #expect(state.applyPreview(result, to: request) == nil)
        #expect(reopened.applyPreview(result, to: request) == nil)
        #expect(reopened.cards.allSatisfy { $0.preview == nil })
    }

    @Test("Sensitive preview hiding defaults to off, migrates existing settings to off, and survives presets")
    func settingsMigration() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        var settings = DockSettings.defaults
        #expect(!settings.windowPeekHideSensitiveEnabled)
        settings.windowPeekHideSensitiveEnabled = true
        let data = try encoder.encode(settings)
        #expect(try decoder.decode(DockSettings.self, from: data).windowPeekHideSensitiveEnabled)
        #expect(DockSettingsOverrides().resolving(settings).windowPeekHideSensitiveEnabled)
        var legacy = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacy.removeValue(forKey: "windowPeekHideSensitiveEnabled")
        let migrated = try decoder.decode(DockSettings.self, from: JSONSerialization.data(withJSONObject: legacy))
        #expect(!migrated.windowPeekHideSensitiveEnabled)
        #expect(!DockSettingsOverrides().resolving(migrated).windowPeekHideSensitiveEnabled)
        for preset in WindowPeekPreset.allCases {
            var candidate = settings
            preset.apply(to: &candidate)
            #expect(candidate.windowPeekHideSensitiveEnabled)
        }
    }

    @Test("Unchecked frames are immediately clear with no reveal control")
    func uncheckedFrame() throws {
        let state = makePeek().state
        let preview = ClassifiedWindowPreview.unchecked(try image())
        #expect(preview.decision == .clear)
        #expect(preview.clearedImage != nil)
        state.applyPreview(preview, to: state.cards[0])
        #expect(state.cards[0].thumbnail != nil)
        #expect(!state.cards[0].previewUnavailable)
        #expect(state.previewControl(for: state.cards[0]) == nil)
    }

    @Test("Hub Windows passes the privacy setting to thumbnail capture and refreshes when toggled while open")
    func hubWindowsPrivacyToggle() async throws {
        let sample = try image()
        let source = RecordingHubWindowsSource(image: sample)
        let model = HubWindowsModel(source: source, openAccessibilitySettings: {}, openScreenRecordingSettings: {})
        var hideSensitive = false
        model.hideSensitivePreviews = { hideSensitive }
        let shell = StubHubShell()

        model.hubTabDidAppear(shell: shell)
        await source.waitForCaptureCount(1)
        #expect(source.hideSensitiveFlags == [false])

        // An unrelated settings change must not trigger a rediscovery.
        model.privacySettingDidChange()
        await Task.yield()
        #expect(source.discoverCount == 1)

        // Turning privacy on while the tab is open refreshes and re-captures with hideSensitive = true.
        hideSensitive = true
        model.privacySettingDidChange()
        await source.waitForCaptureCount(2)
        #expect(source.hideSensitiveFlags == [false, true])

        // Once the tab disappears, toggling the setting does not refresh.
        model.hubTabDidDisappear(.closed)
        hideSensitive = false
        model.privacySettingDidChange()
        await Task.yield()
        #expect(source.discoverCount == 2)
    }

    @Test("The bundled Core ML model produces a sensitive confidence score")
    func bundledModel() throws {
        let url = try #require(Bundle.main.url(forResource: "SensitiveWindowPreview", withExtension: "mlmodelc"))
        let model = try WindowPreviewScoring.load(url)
        // The hosted runner lacks Vision's OCR backend. Exercise the same image scoring the app uses.
        let score = try WindowPreviewScoring.score(try image(), model: model)
        #expect((0...1).contains(score))
    }

    private func frame(_ decision: WindowPreviewDecision) async throws -> ClassifiedWindowPreview {
        await ClassifiedWindowPreview.classify(try image(), using: FixedPreviewClassifier(decision: decision))
    }

    private func image() throws -> CGImage {
        let context = try #require(CGContext(data: nil, width: 240, height: 150, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(gray: 0.8, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 240, height: 150))
        return try #require(context.makeImage())
    }

    private func makePeek() -> WindowPeekPanelController {
        let item = DockItem(reference: ApplicationReference(bundleIdentifier: "test.previewPrivacy",
            url: URL(fileURLWithPath: "/Test/PreviewPrivacy.app"), name: "Test app"),
            icon: NSImage(size: CGSize(width: 32, height: 32)),
            isFavorite: true, isRunning: true, isAvailable: true)
        let anchor = WindowPeekAnchor(icon: CGRect(x: 200, y: 40, width: 48, height: 48), edge: .bottom,
                                      visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let peek = WindowPeekPanelController(item: item, anchor: anchor, settings: .defaults, keyboard: true)
        let session = UUID()
        peek.state.cards = (0..<2).map { index in
            let summary = ApplicationWindowSummary(
                token: .init(sessionID: session, id: UUID()), processIdentifier: 42,
                title: "Window \(index)", frame: CGRect(x: 100, y: 100, width: 800, height: 600),
                isMinimized: false, isMain: index == 0)
            return WindowPeekCard(window: summary)
        }
        peek.state.phase = .windows
        peek.state.selectedID = peek.state.cards.first?.id
        return peek
    }
}

private nonisolated struct FixedPreviewClassifier: WindowPreviewClassifying {
    let decision: WindowPreviewDecision

    func classify(_ image: CGImage) async -> WindowPreviewDecision { decision }
}

private actor SuspendedPreviewClassifier: WindowPreviewClassifying {
    private var result: CheckedContinuation<WindowPreviewDecision, Never>?
    private var request: CheckedContinuation<Void, Never>?

    func classify(_ image: CGImage) async -> WindowPreviewDecision {
        await withCheckedContinuation { continuation in
            result = continuation
            request?.resume()
            request = nil
        }
    }

    func waitForRequest() async {
        guard result == nil else { return }
        await withCheckedContinuation { request = $0 }
    }

    func finish(_ decision: WindowPreviewDecision) {
        result?.resume(returning: decision)
        result = nil
    }
}

@MainActor
private final class StubHubShell: HubShell {
    func close() {}
    func select(_ tab: HubTab) {}
    func focusSearchField() {}
    func focusContent() {}
}

@MainActor
private final class RecordingHubWindowsSource: HubWindowsSource {
    private let image: CGImage
    private(set) var discoverCount = 0
    private(set) var hideSensitiveFlags: [Bool] = []
    private var captureWaiter: (target: Int, continuation: CheckedContinuation<Void, Never>)?

    init(image: CGImage) { self.image = image }

    func runningApps() -> [HubRunningApp] {
        [HubRunningApp(
            app: HubRunningAppSnapshot(id: "test.app", name: "Test", processIdentifier: 42, isHidden: false, isActive: true),
            icon: NSImage(size: CGSize(width: 16, height: 16)))]
    }

    func discover(apps: [HubRunningAppSnapshot]) async -> HubWindowDiscovery {
        discoverCount += 1
        let window = HubDiscoveredWindow(
            id: UUID(), appID: "test.app", processIdentifier: 42, title: "Main",
            frame: CGRect(x: 0, y: 0, width: 800, height: 500), state: .visible,
            token: nil, captureID: 101, stackOrder: 0)
        return HubWindowDiscovery(windows: [window], access: HubWindowAccess(windows: true, thumbnails: true),
                                  sessionID: UUID())
    }

    func thumbnail(_ number: CGWindowID, fittingPixels pixels: CGSize, session: UUID,
                   hideSensitive: Bool) async -> ClassifiedWindowPreview? {
        hideSensitiveFlags.append(hideSensitive)
        if let waiter = captureWaiter, hideSensitiveFlags.count >= waiter.target {
            captureWaiter = nil
            waiter.continuation.resume()
        }
        return ClassifiedWindowPreview.unchecked(image)
    }

    func activate(_ window: HubDiscoveredWindow) async {}
    func end(session: UUID) async {}

    func waitForCaptureCount(_ count: Int) async {
        guard hideSensitiveFlags.count < count else { return }
        await withCheckedContinuation { continuation in
            captureWaiter = (count, continuation)
        }
    }
}
