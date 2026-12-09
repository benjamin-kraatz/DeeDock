import CoreAI
import Foundation

/// `LookoutBench prepare`: prepares (specializes) every model of Core AI bundles for this Mac ahead of use, as a
/// service would right after the download or an OS update, so the first search doesn't wait for it. It calls
/// `AIModel.specialize` with the options `CoreAIEmbeddings` loads each component with (its first compute unit; the
/// GPU with frequent reshapes), so the package then finds the entries in the same cache. Prints each model's time and
/// the process's memory, which preparation raises until the process exits.
enum PrepareCommand {
    static func run(bundles: [URL], fresh: Bool) throws {
        guard !bundles.isEmpty else { throw BenchFailure("missing --bundle <folder>") }
        if fresh { CoreAIEmbedder.forgetPrepared(bundles) }
        let before = ProcessMemory.sample()
        var seen = Set<String>()
        let total = Date()
        for bundle in bundles {
            for (name, url, unit) in try components(of: bundle) {
                // A photo bundle names the main bundle's text models: prepare each file once.
                guard seen.insert(url.standardizedFileURL.path).inserted else { continue }
                let options = {
                    var options = SpecializationOptions(preferredComputeUnitKind: unit == "gpu" ? .gpu : .neuralEngine)
                    if unit == "gpu" { options.expectFrequentReshapes = true }
                    return options
                }()
                let cached = (try? AIModelCache.default.model(for: url, options: options)) != nil
                let started = Date()
                _ = try CoreAIEmbedder.blocking { _ = try await AIModel.specialize(contentsOf: url, options: options) }
                print(String(format: "%@/%@ on %@: %.1f s%@", bundle.lastPathComponent, name, unit,
                             Date().timeIntervalSince(started), cached ? " (was cached)" : ""))
            }
        }
        print(String(format: "prepared in %.1f s", Date().timeIntervalSince(total)))
        if let memory = ProcessMemory.sample() {
            let base = before.map { ProcessMemory.megabytes($0.footprint) } ?? 0
            print(String(format: "memory: footprint %.0f MB (+%.0f), peak %.0f MB", ProcessMemory.megabytes(memory.footprint),
                         ProcessMemory.megabytes(memory.footprint) - base, ProcessMemory.megabytes(memory.peakFootprint)))
        }
    }

    /// Each component's asset name, `.aimodel` and first compute unit, from the bundle's `metadata.json`.
    private static func components(of bundle: URL) throws -> [(String, URL, String)] {
        let data = try Data(contentsOf: bundle.appendingPathComponent("metadata.json"))
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let assets = root["assets"] as? [String: String],
              let embedding = root["embedding"] as? [String: Any],
              let components = embedding["components"] as? [String: [String: Any]]
        else { throw BenchFailure("\(bundle.path) has no embedding components") }
        return try components.sorted { $0.key < $1.key }.map { name, component in
            guard let asset = component["asset"] as? String, let path = assets[asset],
                  let unit = (component["compute_units"] as? [String])?.first
            else { throw BenchFailure("\(name) names no asset or compute unit") }
            return (name, bundle.appendingPathComponent(path), unit)
        }
    }
}
