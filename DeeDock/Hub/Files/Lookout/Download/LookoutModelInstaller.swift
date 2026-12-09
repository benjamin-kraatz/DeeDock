import Foundation

/// Checks downloaded model files and puts the bundle in place in `LookoutPaths.models`.
///
/// Each file is verified and moved into the bundle's staging folder (`ModelFiles.staging(in:)`) as it arrives; only a
/// file whose size and SHA-256 match the pinned ones gets there, so `ModelFiles.missing` treats any file there as
/// good. Once all are there, `finish` adds the `photos/tokenizer` link and renames the staging folder to the bundle's
/// (`ModelFiles.bundle(in:)`) in one step, so the services never see half a bundle. Then the llama.cpp files earlier
/// versions downloaded are deleted (`removeLegacy`).
nonisolated enum LookoutModelInstaller {
    /// Verifies `partial` against `file` and moves it into the bundle's staging folder in `models`, replacing anything
    /// at its path.
    ///
    /// Hashing reads the file in 8 MB pieces (`ModelFiles.sha256`, about a third of a second for a 311 MB file) on
    /// `queue`, never on Swift's cooperative thread pool (`LookoutBlockingWork`). A mismatch deletes the partial file,
    /// so the next attempt starts from scratch. Cancelling the caller stops the hashing between pieces and keeps the
    /// partial file, so the next run verifies it again; a file that was verified is moved into place.
    ///
    /// - Throws: `LookoutDownloadError.incomplete` or `.checksumMismatch`, `.write` when the file can't be read
    ///   or moved, or `CancellationError`.
    static func install(_ file: ModelFiles.File, from partial: URL, into models: URL) async throws {
        try await LookoutBlockingWork.run(on: queue) { cancellation in
            try installNow(file, from: partial, into: models, checkCancellation: cancellation.check)
        }
    }

    /// Completes the bundle once every file is in its staging folder: makes the `photos/tokenizer` link, moves the
    /// folder into place, then deletes the llama.cpp files (`removeLegacy`) from `models` and `partials`.
    ///
    /// - Throws: `LookoutDownloadError.write` when the link can't be made or the folder can't be moved.
    static func finish(into models: URL, partials: URL) async throws {
        try await LookoutBlockingWork.run(on: queue) { _ in
            try finishNow(into: models, partials: partials)
        }
    }

    /// Deletes what Lookout ran on llama.cpp with (`ModelFiles.GGUF`: 865 MB), and their unfinished downloads, once
    /// the Core AI bundle is in place. Does nothing before that, so a download that never finishes leaves them be.
    /// Runs on the calling thread; a file that can't be deleted stays for the next launch.
    static func removeLegacy(models: URL, partials: URL) {
        guard ModelFiles.isInstalled(in: models) else { return }
        let fileManager = FileManager.default
        for file in ModelFiles.GGUF.all {
            for url in [models.appending(path: file.name), partials.appending(path: file.name + ".partial")]
            where fileManager.fileExists(atPath: url.path) {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    /// Where downloaded files are hashed and moved, at the priority the download runs at.
    private static let queue = DispatchQueue(label: "Lookout.ModelInstall", qos: .userInitiated)

    /// `install` on the calling thread.
    ///
    /// - Parameter checkCancellation: Asked between the hash's pieces; a `CancellationError` it throws passes through
    ///   and leaves the partial file as it is.
    static func installNow(_ file: ModelFiles.File, from partial: URL, into models: URL,
                           checkCancellation: () throws -> Void = {}) throws {
        let fileManager = FileManager.default
        let size = (try? fileManager.attributesOfItem(atPath: partial.path)[.size] as? Int64) ?? -1
        guard size == file.bytes else {
            try? fileManager.removeItem(at: partial)
            throw LookoutDownloadError.incomplete
        }
        let digest: String
        do {
            digest = try ModelFiles.sha256(of: partial, checkCancellation: checkCancellation)
        } catch let cancelled as CancellationError {
            throw cancelled
        } catch {
            throw LookoutDownloadError.write(reason: error.localizedDescription)
        }
        guard digest == file.sha256 else {
            try? fileManager.removeItem(at: partial)
            throw LookoutDownloadError.checksumMismatch
        }
        do {
            let destination = ModelFiles.staging(in: models).appending(path: file.name, directoryHint: .notDirectory)
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(),
                                            withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: destination.path) { try fileManager.removeItem(at: destination) }
            try fileManager.moveItem(at: partial, to: destination)
        } catch {
            throw LookoutDownloadError.write(reason: error.localizedDescription)
        }
    }

    /// `finish` on the calling thread.
    static func finishNow(into models: URL, partials: URL) throws {
        let fileManager = FileManager.default
        let staging = ModelFiles.staging(in: models)
        let bundle = ModelFiles.bundle(in: models)
        do {
            // The photo bundle's metadata names `tokenizer` beside it; it's the main bundle's (Hugging Face keeps no
            // links, so the link is made here). Only when the bundle has a photos folder (tests use flat fakes).
            let photos = staging.appending(path: "photos", directoryHint: .isDirectory)
            let link = photos.appending(path: "tokenizer", directoryHint: .notDirectory)
            if fileManager.fileExists(atPath: photos.path),
               (try? fileManager.destinationOfSymbolicLink(atPath: link.path)) == nil {
                try fileManager.createSymbolicLink(atPath: link.path, withDestinationPath: "../tokenizer")
            }
            if fileManager.fileExists(atPath: bundle.path) || (try? fileManager.destinationOfSymbolicLink(
                atPath: bundle.path)) != nil {
                try fileManager.removeItem(at: bundle)
            }
            try fileManager.moveItem(at: staging, to: bundle)
        } catch {
            throw LookoutDownloadError.write(reason: error.localizedDescription)
        }
        try? fileManager.removeItem(at: partials.appending(path: ModelFiles.folderName, directoryHint: .isDirectory))
        removeLegacy(models: models, partials: partials)
    }
}

/// The free-space check before a download.
nonisolated enum LookoutDiskSpace {
    /// Room kept free beyond the files themselves. A fresh download of the bundle then needs about 1.4 GB.
    static let headroom: Int64 = 128 << 20

    /// The bytes still to fetch for `files` given what's already in their partial files, plus `headroom`.
    static func required(for files: [ModelFiles.File], alreadyDownloaded: [String: Int64]) -> Int64 {
        files.reduce(headroom) { $0 + max($1.bytes - (alreadyDownloaded[$1.name] ?? 0), 0) }
    }

    /// Free space for important data on the volume holding `url` (or its nearest existing parent), or nil when
    /// macOS can't say.
    static func available(at url: URL) -> Int64? {
        var folder = url
        while !FileManager.default.fileExists(atPath: folder.path), folder.path != "/" {
            folder = folder.deletingLastPathComponent()
        }
        let values = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage
    }
}
