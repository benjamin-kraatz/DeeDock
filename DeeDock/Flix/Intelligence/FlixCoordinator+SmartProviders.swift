import Foundation

extension FlixCoordinator {
    /// Installs the background providers Flix Pick ranks with: the analysis cache (captions and
    /// document kinds), Threads, and pick memory.
    ///
    /// Call once, before ``start()``. The providers share one `FlixSmartServices` (Lookout and the
    /// analysis cache); their own background work stops, and their caches are written, through
    /// ``stopProviders`` when Flix stops.
    ///
    /// - Parameter lookout: The Hub's Lookout engine; nil (or Lookout off) groups threads by names,
    ///   folders, and time alone.
    func installSmartProviders(lookout: LookoutEngine?) {
        let services = FlixSmartServices(lookout: lookout, settingsStore: settingsStore, history: history,
                                         intelligence: intelligence,
                                         storage: FlixSmartServices.liveStorage) { [weak self] in
            self?.readPolicy ?? FlixReadPolicy(allowedRoots: [])
        }
        services.load()
        let analysis = FlixAnalysisProvider(services: services)
        // The sensitive guard's rules give a fast first verdict; Apple Intelligence's reading of a
        // document (its kind) settles it, for the same file version only.
        if let sensitive {
            sensitive.documentKind = { [weak services] path, modified in
                guard let record = services?.analyses[path], let modified, let read = record.stamp.modified,
                      abs(read.timeIntervalSince(modified)) < 0.001 else { return nil }
                return record.documentKind
            }
            analysis.documentRead = { [weak sensitive] path in sensitive?.documentRead(path) }
        }
        let threads = FlixThreadProvider(services: services)
        let memory = FlixDragMemoryProvider(services: services)

        // Each slot is set on the existing value, never by assigning a fresh one.
        intelligence.providers.analysis = analysis
        intelligence.providers.threads = threads
        intelligence.providers.dragMemory = memory

        // Settings' "What powers it" follows Lookout and Apple Intelligence as they change.
        let engines = FlixEngineMonitor(intelligence: intelligence, lookout: lookout)
        engines.start()

        // The master switch went off: cancel running work, keep the caches.
        pauseProviders.append {
            analysis.stop()
            threads.stop()
        }
        stopProviders.append {
            engines.stop()
            analysis.stop()
            threads.stop()
            memory.stop()
            services.stop()
        }
    }
}
