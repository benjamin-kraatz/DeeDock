import Foundation

/// Which embedding runtime a bench command runs on: `--runtime llama` (the default, the vendored llama.cpp, with
/// `--models`) or `--runtime coreai` (Apple's Core AI, with `--bundle`). Vectors of the two never share an index:
/// their vector sources differ, so the indexer empties an index built with the other one.
enum BenchRuntime {
    case llama(models: URL)
    case coreAI(bundle: URL, photoBundle: URL?, fresh: Bool, recovers: Bool)

    /// - Throws: `BenchFailure` for an unknown runtime or a missing folder.
    init(_ arguments: BenchArguments) throws {
        switch arguments.text("runtime") ?? "llama" {
        case "llama": self = .llama(models: try arguments.requiredFolder("models"))
        case "coreai":
            self = .coreAI(bundle: try arguments.requiredFolder("bundle"),
                           photoBundle: arguments.folder("photo-bundle"),
                           fresh: arguments.texts("fresh").contains("yes"),
                           recovers: arguments.texts("recover").contains("yes"))
        case let other: throw BenchFailure("unknown --runtime \(other): llama or coreai")
        }
    }

    /// Starts the runtime. `textOnly` loads only llama.cpp's text model, as the query service does; Core AI loads
    /// each tower on its first use anyway.
    func makeEmbedder(textOnly: Bool) throws -> any Embedder {
        switch self {
        case .llama(let models): try LlamaEmbedder(models: LlamaModels.locate(in: models), textOnly: textOnly)
        case .coreAI(let bundle, let photoBundle, let fresh, let recovers):
            try CoreAIEmbedder(bundle: bundle, photoBundle: photoBundle, fresh: fresh, recovers: recovers)
        }
    }

    var vectorSource: String {
        switch self {
        case .llama: LlamaEmbedder.modelInfo.vectorSource
        case .coreAI(let bundle, _, _, _): CoreAIEmbedder.modelInfo(bundle: bundle).vectorSource
        }
    }

    /// The index settings for this runtime. Without a photo bundle, Core AI's image encoder takes 280 soft tokens, so
    /// photos are sized for 280 too rather than sized for 140 and then scaled up by `CoreAIEmbeddings`.
    var indexOptions: IndexOptions {
        var options = IndexOptions()
        if case .coreAI(_, nil, _, _) = self { options.photoBudget = 280 }
        return options
    }
}
