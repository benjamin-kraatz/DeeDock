import AppKit

/// One copy, read and bounded. No pasteboard object is kept.
nonisolated enum ClipboardPayload: Equatable, Sendable {
    /// Plain text (a copied link is text too), cut at `ClipboardLimits.maximumTextCharacters`.
    /// `length` is the length of the copy before cutting, in UTF-16 units (close to characters, and free to read for a
    /// huge copy, where counting characters would walk all of it).
    case text(String, length: Int)
    /// Copied files: their names only, never the files.
    case fileNames([String])
    /// Picture bytes as the pasteboard had them (PNG or TIFF), not yet decoded.
    case picture(Data)
}

/// Whether macOS lets DOKK read the pasteboard in the background (`NSPasteboard.accessBehavior`, macOS 15.4 and
/// later). Reading another app's copy without a paste the person started is what the system asks about.
nonisolated enum ClipboardPasteboardAccess: Equatable, Sendable {
    /// Allowed, or not decided yet: macOS may ask the person once.
    case allowed
    /// macOS asks the person each time DOKK reads.
    case asks
    /// The person chose Deny in System Settings: nothing can be kept.
    case denied

    @MainActor init(_ pasteboard: NSPasteboard) {
        switch pasteboard.accessBehavior {
        case .alwaysDeny: self = .denied
        case .ask: self = .asks
        default: self = .allowed
        }
    }
}

/// Turns the pasteboard's current contents into a payload. Called only after `ClipboardCaptureRules` said `read`.
///
/// One representation is read: file URLs win over the names and icons that come with them, pictures over their text
/// fallbacks, and text comes last. A copy of files never reads the files.
@MainActor
enum ClipboardReader {
    static func read(from pasteboard: NSPasteboard) -> ClipboardPayload? {
        let items = pasteboard.pasteboardItems ?? []
        guard let first = items.first else { return nil }

        if first.types.contains(.fileURL) {
            let names = items.prefix(ClipboardLimits.maximumFileNames).compactMap { item -> String? in
                guard let string = item.string(forType: .fileURL), let url = URL(string: string), url.isFileURL
                else { return nil }
                let name = url.lastPathComponent
                return name.isEmpty ? nil : name
            }
            if !names.isEmpty { return .fileNames(names) }
        }
        if let type = first.availableType(from: [.png, .tiff]) {
            guard let data = first.data(forType: type), !data.isEmpty,
                  data.count <= ClipboardLimits.maximumPictureInputBytes else { return nil }
            return .picture(data)
        }
        if let string = first.string(forType: .string) {
            guard !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            let length = string.utf16.count
            return .text(String(string.prefix(ClipboardLimits.maximumTextCharacters)), length: length)
        }
        return nil
    }
}
