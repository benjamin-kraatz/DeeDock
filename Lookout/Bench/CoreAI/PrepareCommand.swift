import Foundation

/// `LookoutBench prepare`: prepares (specializes) every model of a Core AI bundle for this Mac ahead of use, as a
/// service would right after the download or an OS update, so the first search doesn't wait for it
/// (`CoreAIRuntime.prepare`). Prints each model's time and the process's memory, which preparing raises until the
/// process exits.
enum PrepareCommand {
    static func run(bundle: URL, fresh: Bool) throws {
        guard let models = CoreAIModels.bundle(at: bundle) else {
            throw BenchFailure("\(bundle.path) needs metadata.json and photos/metadata.json")
        }
        if fresh { CoreAIRuntime.forgetPrepared(models) }
        let before = ProcessMemory.sample()
        let total = Date()
        try CoreAIRuntime.prepare(models) { name, unit, seconds, wasCached in
            print(String(format: "%@ on %@: %.1f s%@", name, unit, seconds, wasCached ? " (was prepared)" : ""))
        }
        print(String(format: "prepared in %.1f s", Date().timeIntervalSince(total)))
        if let memory = ProcessMemory.sample() {
            let base = before.map { ProcessMemory.megabytes($0.footprint) } ?? 0
            print(String(format: "memory: footprint %.0f MB (+%.0f), peak %.0f MB", ProcessMemory.megabytes(memory.footprint),
                         ProcessMemory.megabytes(memory.footprint) - base, ProcessMemory.megabytes(memory.peakFootprint)))
        }
    }
}
