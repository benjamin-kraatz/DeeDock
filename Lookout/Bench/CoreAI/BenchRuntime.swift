import Foundation

/// Which embedding runtime a bench command runs on: `--runtime llama` (the default, the vendored llama.cpp, with
/// `--models`) or `--runtime coreai` (Apple's Core AI, with `--bundle`). Vectors of the two never share an index:
/// their vector sources differ, so the indexer empties an index built with the other one.
enum BenchRuntime {
    case llama(models: URL)
    case coreAI(bundle: URL)

    /// - Throws: `BenchFailure` for an unknown runtime or a missing folder.
    init(_ arguments: BenchArguments) throws {
        switch arguments.text("runtime") ?? "llama" {
        case "llama": self = .llama(models: try arguments.requiredFolder("models"))
        case "coreai": self = .coreAI(bundle: try arguments.requiredFolder("bundle"))
        case let other: throw BenchFailure("unknown --runtime \(other): llama or coreai")
        }
    }

    /// Starts the runtime. `textOnly` loads only llama.cpp's text model, as the query service does; Core AI loads
    /// each tower on its first use anyway.
    func makeEmbedder(textOnly: Bool) throws -> any Embedder {
        switch self {
        case .llama(let models): try LlamaEmbedder(models: LlamaModels.locate(in: models), textOnly: textOnly)
        case .coreAI(let bundle): try CoreAIEmbedder(bundle: bundle)
        }
    }

    var vectorSource: String {
        switch self {
        case .llama: LlamaEmbedder.modelInfo.vectorSource
        case .coreAI(let bundle): CoreAIEmbedder.modelInfo(bundle: bundle).vectorSource
        }
    }

    /// The index settings for this runtime. Core AI's image encoder always takes 280 soft tokens, so photos are
    /// sized for 280 too rather than sized for 140 and then scaled up by `CoreAIEmbeddings`.
    var indexOptions: IndexOptions {
        var options = IndexOptions()
        if case .coreAI = self { options.photoBudget = 280 }
        return options
    }
}
