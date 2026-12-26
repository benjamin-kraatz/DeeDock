import Foundation
@testable import DeeDock

/// Records what the engine asks of the index service, and lets a test play the service's side: statuses,
/// interruptions, a process that exited.
@MainActor final class FakeIndexConnection: LookoutIndexControlling {
    enum Call: Equatable {
        case start(LookoutIndexConfiguration)
        case syncNow, pause, resume, invalidate, resetIndex, closeIndex
        case setBackfillAllowed(Bool)
    }

    var onStatus: ((LookoutIndexStatus) -> Void)?
    var onConnectionEvent: ((LookoutIndexConnectionEvent) -> Void)?
    var isServiceRunning = false
    /// What `closeIndex` throws: the service didn't confirm the close. Nil confirms it.
    var closeError: LookoutIndexCloseError?
    private(set) var calls: [Call] = []

    func start(_ configuration: LookoutIndexConfiguration) {
        calls.append(.start(configuration))
        isServiceRunning = true
    }

    func syncNow() {
        calls.append(.syncNow)
        isServiceRunning = true
    }

    func setBackfillAllowed(_ allowed: Bool) { calls.append(.setBackfillAllowed(allowed)) }
    func pause() { calls.append(.pause) }

    func resume() {
        calls.append(.resume)
        isServiceRunning = true
    }

    func invalidate() {
        calls.append(.invalidate)
        isServiceRunning = false
    }

    func resetIndex() { calls.append(.resetIndex) }

    func closeIndex(timeout: Duration) async throws {
        calls.append(.closeIndex)
        if let closeError { throw closeError }
    }

    func clearCalls() { calls.removeAll() }

    /// The service reports `status`.
    func send(_ status: LookoutIndexStatus) { onStatus?(status) }

    /// The service process ended.
    func interrupt() {
        isServiceRunning = false
        onConnectionEvent?(.interrupted)
    }

    var configurations: [LookoutIndexConfiguration] {
        calls.compactMap { if case .start(let configuration) = $0 { configuration } else { nil } }
    }
}

/// A query encoder with a chosen delay, warmth and outcome.
@MainActor final class FakeQueryEncoder: LookoutQueryEncoding {
    var isWarm = true
    var delay: Duration = .zero
    var delays: [String: Duration] = [:]
    var fails = false
    private(set) var embedded: [String] = []
    private(set) var warmUps = 0

    func warmUp() async throws {
        warmUps += 1
        isWarm = true
    }

    func embed(query: String) async throws -> [Float] {
        embedded.append(query)
        try await Task.sleep(for: delays[query] ?? delay)
        if fails { throw LookoutEncoderError.service("no model") }
        return LookoutSearchIndex.query
    }

    func invalidate() {}
}

/// An index reader that answers with an empty result set naming the query (`terms == [text]`) and whether a vector
/// came with it, after a chosen delay per query and pass.
actor FakeIndexReader: LookoutIndexSearching {
    private(set) var requests: [LookoutSearchRequest] = []
    private(set) var prepared = 0
    private(set) var released = 0
    private(set) var changes = 0
    private(set) var closed = 0
    var counts: [String: Int] = [:]
    private var keywordDelays: [String: Duration] = [:]
    private var available = true

    func setKeywordDelay(_ delay: Duration, for text: String) { keywordDelays[text] = delay }
    func setAvailable(_ available: Bool) { self.available = available }

    func search(_ request: LookoutSearchRequest) async throws -> LookoutResultSet? {
        requests.append(request)
        if request.vector == nil, request.prefixLast, let delay = keywordDelays[request.text] {
            try? await Task.sleep(for: delay)
        }
        guard available else { return nil }
        return LookoutResultSet(ranked: [], terms: [request.text], isLookup: false, usedMeaning: request.vector != nil)
    }

    func prepareVectors() { prepared += 1 }
    func releaseVectors() { released += 1 }
    func indexDidChange() { changes += 1 }
    func closeIndex() { closed += 1 }
    func searchableFileCounts(under folders: [String]) -> [String: Int] { counts.filter { folders.contains($0.key) } }
}

@MainActor final class FakeMonitor: LookoutMonitoring {
    private(set) var startedRoots: [String]?
    private(set) var watched: [[String]] = []
    private(set) var stopped = 0
    private var onEvent: ((LookoutMonitorEvent) -> Void)?

    /// The options of the latest `start` or `watch`.
    private(set) var options: IndexOptions?

    func start(roots: [String], options: IndexOptions, onEvent: @escaping (LookoutMonitorEvent) -> Void) {
        startedRoots = roots
        self.options = options
        self.onEvent = onEvent
    }

    func watch(roots: [String], options: IndexOptions) {
        watched.append(roots)
        self.options = options
    }

    func stop() {
        stopped += 1
        onEvent = nil
    }

    func emit(_ event: LookoutMonitorEvent) { onEvent?(event) }
}

@MainActor final class FakePowerPolicy: LookoutPowerPolicing {
    var blocker: LookoutBackfillBlocker?
    private(set) var indexOnBattery: Bool?
    private var onChange: ((LookoutBackfillBlocker?) -> Void)?

    func start(indexOnBattery: Bool, onChange: @escaping (LookoutBackfillBlocker?) -> Void) {
        self.indexOnBattery = indexOnBattery
        self.onChange = onChange
    }

    func setIndexOnBattery(_ indexOnBattery: Bool) { self.indexOnBattery = indexOnBattery }
    func stop() { onChange = nil }

    func emit(_ blocker: LookoutBackfillBlocker?) {
        self.blocker = blocker
        onChange?(blocker)
    }
}

/// Waits until `condition` holds, for at most `timeout`.
///
/// The deadline is generous on purpose: CI runs the whole test target in parallel on a few cores, where a step that
/// takes milliseconds here can wait seconds for a thread. It only bounds a test that's really stuck; a passing test
/// returns as soon as its condition holds. Polling starts every 2 ms and backs off to every 50 ms, so dozens of
/// waiting tests don't keep the main actor busy with checks.
@MainActor func eventually(timeout: Duration = .seconds(120), _ condition: () async -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    var pause = Duration.milliseconds(2)
    while ContinuousClock.now < deadline {
        if await condition() { return true }
        try? await Task.sleep(for: pause)
        pause = min(pause * 2, .milliseconds(50))
    }
    return await condition()
}
