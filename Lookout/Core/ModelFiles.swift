// Adapted from DigUp (MIT, © 2026 Abdur Rahim) — https://github.com/ARahim3/DigUp

import CryptoKit
import Foundation

/// The EmbeddingGemma 2 files Lookout runs: the Core AI bundle for the Neural Engine (`CoreAIModels`), at one pinned
/// revision of its Hugging Face repository. It's `apple/coreai-models`' iOS export of google/embeddinggemma-2 at
/// f9972ac, with a 2,048-token text function and a second image encoder for photos; the repository's model card says
/// how it was made.
///
/// The app downloads the files into `staging(in:)`, one verified file at a time, then moves the finished folder to
/// `bundle(in:)` in one step (`LookoutModelInstaller`), so the services only ever see a complete bundle. Changing the
/// revision or a file needs a new download, but not a new index as long as the vectors stay in `vectorSource`'s space.
nonisolated enum ModelFiles {
    static let repository = "benndevx/embeddinggemma-2-coreai"
    static let revision = "16c22d31518c8a0f78c56e4de611d19005eb9ef7"

    /// The bundle's folder in the models folder.
    static let folderName = CoreAIModels.folderName
    /// Where verified files collect until the whole bundle is there.
    static let stagingName = folderName + ".incomplete"

    /// The vector space of every Lookout index, in its fingerprint (`WorkerInfo.space`). It's the source llama.cpp
    /// reported when Lookout ran on ggml-org's Q8_0 files (`GGUF`): the Core AI bundle makes the same vectors (cosine
    /// ≥ 0.9998 on every kind of input, the same eval score), so indexes made then are kept. Never change it unless
    /// the vectors change; a new value makes every index embed again.
    static let vectorSource = "google/embeddinggemma-2@bfcd298 llama.cpp-vectors1 text-q8_0+mmproj-q8_0"

    /// One model file, with the size and checksum a download must match.
    struct File: Sendable, Equatable {
        /// The path inside the bundle (`photos/image_encoder.aimodel/main.mlirb`), also the path in the repository.
        let name: String
        let bytes: Int64
        /// Lowercase hex.
        let sha256: String
        var repository = ModelFiles.repository
        var revision = ModelFiles.revision

        /// Part of an image encoder, which onboarding lists as "Pictures"; the rest (the text models, the tokenizer
        /// and the bundle's metadata) is "Words".
        var isPictures: Bool { name.hasPrefix("image_encoder.aimodel/") || name.hasPrefix("photos/") }

        /// Hugging Face's address for this file at the pinned revision (it redirects to a CDN that takes HTTP ranges).
        var url: URL {
            URL(string: "https://huggingface.co/\(repository)/resolve/\(revision)/\(name)")!
        }
    }

    /// The bundle's files, in download order: the large models first. `photos/tokenizer` isn't one of them: it's a
    /// link to `../tokenizer` that the installer makes, since Hugging Face doesn't keep links.
    static let all: [File] = [
        File(name: "token_table.aimodel/main.mlirb", bytes: 268_436_242,
             sha256: "eac93678a065149d2444d7709eb3da22ecc63411fdf21f0085902bd6f6a55744"),
        File(name: "encoder.aimodel/main.mlirb", bytes: 311_299_559,
             sha256: "968c7240b64361b4ca4d02bfe8446aceac13dc86eef8ef8aa287ac182884d0ce"),
        File(name: "image_encoder.aimodel/main.mlirb", bytes: 306_959_995,
             sha256: "51e7210b1fe51d29650c8017ab135c4eaaf6235613728d18ab9716ef9f0a9ba3"),
        File(name: "photos/image_encoder.aimodel/main.mlirb", bytes: 305_614_684,
             sha256: "0adad18e049879db33e98688320064491e41bc6602a86d21e501555f37d27d88"),
        File(name: "tokenizer/tokenizer.json", bytes: 32_170_511,
             sha256: "272df74b73d9e94cc5d5da23d1f5dbda565fff95d14d7057d364f7e70d7ceb74"),
        File(name: "tokenizer/tokenizer_config.json", bytes: 1_599,
             sha256: "17bd5d6e9364ca49a534e1502076593317c298d4a663623091ed45388f004874"),
        File(name: "token_table.aimodel/main.hash", bytes: 32,
             sha256: "a2d5c92f444a57174b166f95bada00239721b98213071d8c536598b8698ae65f"),
        File(name: "token_table.aimodel/metadata.json", bytes: 460,
             sha256: "32732e0d550a268bee5e21817e83aa5bd666a54d0c7e26155af9a42d78cd754a"),
        File(name: "encoder.aimodel/main.hash", bytes: 32,
             sha256: "4fe4b8c2c6fa077c4d7b78f64c770038b19af18c409a2c70bc0d8f48c9a0ca8c"),
        File(name: "encoder.aimodel/metadata.json", bytes: 456,
             sha256: "f13d2bf9e94b039efb93f51991d48f00b1ca9c8a20ad1654630d28649ad043f1"),
        File(name: "image_encoder.aimodel/main.hash", bytes: 32,
             sha256: "f03e547971fb47d282d116b8fdcedff7064611b966ec1a7c7e5465bd489b1911"),
        File(name: "image_encoder.aimodel/metadata.json", bytes: 462,
             sha256: "df1dd017828edec833687452c81eb0f46d8a18aa526ef742711a30f8c51efee3"),
        File(name: "photos/image_encoder.aimodel/main.hash", bytes: 32,
             sha256: "d25df2454485e37088cf2d159574f292cec1cf269a7bec1617ad605e52fb7403"),
        File(name: "photos/image_encoder.aimodel/metadata.json", bytes: 462,
             sha256: "f360a42c6ffe2d20e3e84cff0f26e5b444a7b8fa71cb5f60d242bb3e18b4e288"),
        File(name: "photos/metadata.json", bytes: 4_543,
             sha256: "5c1f8f9b458870a86f87ff8300fec4e6594c3a591f2e6a5e4c3059a0f26686bf"),
        File(name: "metadata.json", bytes: 4_531,
             sha256: "876f562800e627582332e774a7abef6e1204254b4988e40182f58a5c5473ba50"),
    ]
    static let totalBytes = all.reduce(0) { $0 + $1.bytes }

    /// Where the app keeps them: `~/Library/Application Support/DDock/Lookout/Models`, beside DOKK's other
    /// Application Support data (`Lookout-dev` for a development build).
    static var installed: URL { LookoutPaths.standard.models }

    /// The finished bundle's folder in `models`.
    static func bundle(in models: URL) -> URL {
        models.appending(path: folderName, directoryHint: .isDirectory)
    }

    /// The unfinished bundle's folder in `models`.
    static func staging(in models: URL) -> URL {
        models.appending(path: stagingName, directoryHint: .isDirectory)
    }

    /// The bundle is in place in `models`. Its folder only appears once the whole bundle is there (or a developer
    /// linked one there), so its existence is enough. A later bundle that changes files needs a new folder name.
    static func isInstalled(in models: URL) -> Bool {
        FileManager.default.fileExists(atPath: bundle(in: models).path)
    }

    /// The files of `files` that still have to come: none once the bundle is installed, otherwise those not yet in
    /// its staging folder. Only verified files get there, so being there is enough.
    static func missing(of files: [File] = all, in models: URL) -> [File] {
        guard !isInstalled(in: models) else { return [] }
        let staging = staging(in: models)
        return files.filter { !FileManager.default.fileExists(atPath: staging.appending(path: $0.name).path) }
    }

    /// The SHA-256 of a file as lowercase hex, read in 8 MB pieces (a 311 MB file takes about a third of a second).
    ///
    /// - Throws: The file can't be opened or read.
    ///
    /// - Parameter checkCancellation: Asked before each 8 MB piece; what it throws stops the hashing.
    static func sha256(of url: URL, checkCancellation: () throws -> Void = {}) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            try checkCancellation()
            let done = try autoreleasepool { () -> Bool in
                guard let data = try handle.read(upToCount: 8 << 20), !data.isEmpty else { return true }
                hasher.update(data: data)
                return false
            }
            if done { break }
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// The files Lookout ran on llama.cpp with, up to DEE-179: ggml-org's Q8_0 GGUF conversion. The app deletes them
    /// from the models folder once the Core AI bundle is installed (`LookoutModelInstaller.removeLegacy`), and
    /// `LookoutBench` still runs them for comparisons.
    enum GGUF {
        static let repository = "ggml-org/embeddinggemma-2-GGUF"
        static let revision = "bfcd298762cc34d0357ece5ebdd31791a3a374d8"

        /// The text model (310 MB).
        static let text = File(name: "embeddinggemma-2-Q8_0.gguf", bytes: 309_855_456,
                               sha256: "2188ac1deca4b77dffefd603c2776a9d76d9d74ec01841392982ebb840b09135",
                               repository: repository, revision: revision)
        /// The image and audio encoders (555 MB).
        static let media = File(name: "mmproj-embeddinggemma-2-Q8_0.gguf", bytes: 554_821_024,
                                sha256: "c4a8a52691ecef40618438928bdf9e68379b854e24166f292592353db0aab64f",
                                repository: repository, revision: revision)
        static let all = [text, media]
    }
}
