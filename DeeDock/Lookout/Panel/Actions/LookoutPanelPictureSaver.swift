import Foundation
import os

/// Saves a picture clip to the Downloads folder (⌘S in the panel), as "Clip 2026-12-05 10.24.17.png", with a
/// number added when that name is taken. The copy runs off the main actor.
nonisolated enum LookoutPanelPictureSaver {
    /// - Returns: Where it was saved, or nil when Downloads can't be found or written.
    static func saveToDownloads(_ picture: URL, copiedAt: Date) async -> URL? {
        guard let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
            return nil
        }
        let base = String(localized: .lookoutPanelSavedPictureName(fileStamp(copiedAt)))
        return await Task.detached(priority: .userInitiated) {
            let manager = FileManager.default
            var target = downloads.appending(path: base + ".png", directoryHint: .notDirectory)
            var number = 2
            while manager.fileExists(atPath: target.path) {
                target = downloads.appending(path: "\(base) \(number).png", directoryHint: .notDirectory)
                number += 1
            }
            do {
                try manager.copyItem(at: picture, to: target)
                return target
            } catch {
                LookoutLog.logger.error("Can't save a picture clip: \(String(describing: error), privacy: .public)")
                return nil
            }
        }.value
    }

    /// "2026-12-05 10.24.17" in local time, like the stamp in a screenshot's name: sortable, and free of the colons
    /// Finder shows as slashes.
    static func fileStamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return formatter.string(from: date)
    }
}
