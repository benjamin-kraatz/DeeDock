import Foundation

/// Where an EmbeddingGemma 2 bundle for Apple's Core AI runtime is (`CoreAIEmbedder`): the iOS export of
/// `apple/coreai-models`, which runs on the Neural Engine, in a folder named `folderName` inside a models folder.
///
/// The bundle holds the text models (`token_table.aimodel`, `encoder.aimodel` with functions up to 2,048 tokens), the
/// tokenizer, and the image encoder for screenshots and pages (280 soft tokens). Its `photos/` folder holds a second
/// image encoder for photos (140 soft tokens), with a `metadata.json` that names the main bundle's text models
/// (`../encoder.aimodel`) and a `tokenizer` link to `../tokenizer`. Core AI keys its prepared models by each file's
/// hash, so the photo bundle reuses the text models the main bundle prepared.
///
/// While Lookout still downloads llama.cpp's files, a bundle placed here (or linked here) switches both services to
/// Core AI; without one they run llama.cpp. The two runtimes' vectors are the same space (`WorkerInfo.vectorSource`),
/// so switching keeps the index.
nonisolated struct CoreAIModels: Sendable, Equatable {
    /// The folder's name inside a models folder.
    static let folderName = "embeddinggemma-2-ios"

    /// The main bundle: text, and pictures at 280 soft tokens.
    let bundle: URL
    /// The photo bundle: pictures at 140 soft tokens.
    let photos: URL

    /// The bundle in `folder`, or nil when it isn't there or either `metadata.json` is missing (checked without loading
    /// anything; a link is followed).
    static func locate(in folder: URL) -> CoreAIModels? {
        bundle(at: folder.appendingPathComponent(folderName, isDirectory: true))
    }

    /// The bundle whose folder is `folder` itself (the bench's `--bundle`), or nil as for `locate(in:)`.
    static func bundle(at folder: URL) -> CoreAIModels? {
        let bundle = folder.resolvingSymlinksInPath()
        let photos = bundle.appendingPathComponent("photos", isDirectory: true)
        let manager = FileManager.default
        guard manager.fileExists(atPath: bundle.appendingPathComponent("metadata.json").path),
              manager.fileExists(atPath: photos.appendingPathComponent("metadata.json").path)
        else { return nil }
        return CoreAIModels(bundle: bundle, photos: photos)
    }
}
