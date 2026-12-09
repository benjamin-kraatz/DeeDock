// Adapted from DigUp (MIT, © 2026 Abdur Rahim) — https://github.com/ARahim3/DigUp

/// What the embedding runtime reports about its model; part of the index fingerprint.
nonisolated struct WorkerInfo: Codable, Sendable {
    let model: String
    let revision: String
    let runtime: String
    let dtype: String
    let dim: Int
    let textOnly: Bool
    /// The time from the start of the load to a warm model, once it's loaded.
    let loadSeconds: Double?
    /// Another runtime's `vectorSource`, for a runtime measured to make the same vectors (Core AI's, DEE-179); nil
    /// for a runtime that names its own.
    var space: String? = nil

    /// Vectors from different models, revisions, runtimes or precisions must never share an index, unless they were
    /// measured to be one space (`space`): then the index keeps them, and either runtime's queries search it.
    var vectorSource: String { space ?? "\(model)@\(revision.prefix(7)) \(runtime) \(dtype)" }
}
