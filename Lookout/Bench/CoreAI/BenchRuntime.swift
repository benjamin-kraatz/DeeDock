import Foundation

/// Which embedding runtime a bench command runs on: `--runtime llama` (the default, the vendored llama.cpp, with
/// `--models`) or `--runtime coreai` (Apple's Core AI, with `--bundle`, a `CoreAIModels` bundle folder with its
/// `photos/`). The two report one vector source, so either runtime's queries search the other's index.
enum BenchRuntime {
    case llama(models: URL)
    case coreAI(models: CoreAIModels, fresh: Bool)

    /// - Throws: `BenchFailure` for an unknown runtime, a missing folder, or a bundle without its photo encoder.
    init(_ arguments: BenchArguments) throws {
        switch arguments.text("runtime") ?? "llama" {
        case "llama": self = .llama(models: try arguments.requiredFolder("models"))
        case "coreai":
            let folder = try arguments.requiredFolder("bundle")
            guard let models = CoreAIModels.bundle(at: folder) else {
                throw BenchFailure("\(folder.path) needs metadata.json and photos/metadata.json")
            }
            self = .coreAI(models: models, fresh: arguments.texts("fresh").contains("yes"))
        case let other: throw BenchFailure("unknown --runtime \(other): llama or coreai")
        }
    }

    /// Starts the runtime. `textOnly` loads only llama.cpp's text model, as the query service does; Core AI loads
    /// each tower on its first use anyway. `fresh` deletes Core AI's prepared models first.
    func makeEmbedder(textOnly: Bool) throws -> any Embedder {
        switch self {
        case .llama(let models): return try LlamaEmbedder(models: LlamaModels.locate(in: models), textOnly: textOnly)
        case .coreAI(let models, let fresh):
            if fresh { CoreAIRuntime.forgetPrepared(models) }
            return try CoreAIEmbedder(models: models, priority: .userInitiated)
        }
    }

    var vectorSource: String {
        switch self {
        case .llama: LlamaEmbedder.modelInfo.vectorSource
        case .coreAI: CoreAIEmbedder.modelInfo.vectorSource
        }
    }

    /// The index settings for this runtime: the same for both (photos at 140 soft tokens).
    var indexOptions: IndexOptions { IndexOptions() }
}
