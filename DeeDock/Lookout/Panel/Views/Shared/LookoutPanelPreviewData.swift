#if DEBUG
import Foundation
import UniformTypeIdentifiers

/// Deterministic, made-up clips and files for the panel's previews, modeled on the mockup's samples (an address, a
/// crash message, a chart and a receipt screenshot, a lease). Nothing here reads the clip store, Spotlight or the
/// index; pictures have no files, so they show the placeholder.
@MainActor
enum LookoutPanelPreviewData {
    static let home = "/Users/preview"

    // MARK: Clips

    static let address = clip(1, .text, "Lindenstraße 14\n10969 Berlin", app: "Maps", hoursAgo: 72)
    static let crash = clip(2, .text, "Fatal error: Unexpectedly found nil while implicitly unwrapping an Optional value\nDockLayout.swift:212",
                            app: "Xcode", hoursAgo: 26)
    static let chart = clip(3, .picture, "", ocr: "Revenue by quarter · Q1 Q2 Q3 Q4 · +28%", app: "Keynote",
                            hoursAgo: 25, size: .init(width: 1_440, height: 900))
    static let link = clip(4, .text, "https://developer.apple.com/documentation/appkit/nspasteboard", app: "Safari",
                           hoursAgo: 96)
    static let receipt = clip(5, .picture, "", ocr: "CAFÉ HAFEN · 2× Flat white 8,40 · Lunch menu 14,90 · TOTAL EUR 27,80",
                              app: "Screenshot", hoursAgo: 0.4, size: .init(width: 828, height: 1_400))
    static let meeting = clip(6, .text, "Thursday 14:00 — design review, bring the dock spacing numbers", app: "Notes",
                              hoursAgo: 120, pinned: true)
    static let movingNote = clip(7, .text, "Remember to switch the electricity contract before the move", app: "Notes",
                                 hoursAgo: 200)

    /// The newest first, as the store lists them.
    static let recent = [receipt, crash, chart, address, link, meeting]

    /// Full text for the clips the previews select.
    static let details: [ClipID: ClipDetail] = [
        address.id: ClipDetail(summary: address, text: address.preview, ocrText: nil),
        chart.id: ClipDetail(summary: chart, text: "", ocrText: chart.ocrPreview),
        receipt.id: ClipDetail(summary: receipt, text: "", ocrText: receipt.ocrPreview),
    ]

    /// "lindenstraße": the address by its words and meaning, the moving note weaker, by meaning.
    static let clipResults: ClipSearchResults = {
        var results = ClipSearchResults()
        results.hits = [ClipHit(clip: address, score: 4.2, match: .both),
                        ClipHit(clip: movingNote, score: 1.6, match: .meaning)]
        results.strongCount = 1
        results.usedMeaning = true
        results.terms = ["lindenstraße"]
        return results
    }()

    // MARK: Files

    static let leaseName = file("Documents/Home/Lease-Lindenstrasse.pdf", type: .pdf, kind: "PDF document",
                                size: 1_800_000, daysAgo: 23)
    static let names = [leaseName]

    static let floorPlan = hit("Downloads/Floor plan.png", kind: .image, score: 4.4, match: .meaning, segment: .image,
                               excerpt: "Living · Bed · Kitchen · Bath · 62 m²", daysAgo: 21, size: 640_000)
    static let movingList = hit("Documents/Home/Moving checklist.md", kind: .doc, score: 3.8, match: .both,
                                segment: .chunk, snippet: "Hand over the keys at «Lindenstraße» 14 on 31 December",
                                daysAgo: 9, size: 4_000)
    static let electricity = hit("Documents/Home/Electricity contract.pdf", kind: .pdf, score: 1.7, match: .meaning,
                                 segment: .page, loc: 2, excerpt: "Delivery address: Lindenstr. 14, 10969 Berlin",
                                 daysAgo: 300, size: 220_000)
    static let meaning = (strong: [floorPlan, movingList], weak: [electricity])

    // MARK: Builders

    private static func clip(_ id: ClipID, _ kind: ClipKind, _ text: String, ocr: String? = nil, app: String,
                             hoursAgo: Double, size: ClipSummary.PixelSize? = nil, pinned: Bool = false) -> ClipSummary {
        let date = Date.now.addingTimeInterval(-hoursAgo * 3_600)
        return ClipSummary(id: id, kind: kind, preview: text, ocrPreview: ocr,
                           source: ClipboardSource(bundleID: nil, name: app), copiedAt: date, firstCopiedAt: date,
                           isPinned: pinned, length: text.utf16.count, isTruncated: false, pixelSize: size,
                           pictureURL: nil, thumbnailURL: nil, hasVector: true)
    }

    private static func file(_ relative: String, type: UTType, kind: String, size: Int64,
                             daysAgo: Double) -> HubFileItem {
        let url = URL(filePath: home + "/" + relative)
        let date = Date.now.addingTimeInterval(-daysAgo * 86_400)
        return HubFileItem(url: url, name: url.lastPathComponent, isDirectory: false, isPackage: false,
                           isHidden: false, contentType: type, byteSize: size, modified: date, created: date,
                           volumeIdentifier: nil, kindDescription: kind)
    }

    private static func hit(_ relative: String, kind: FileKind, score: Double, match: LookoutHit.Match,
                            segment: SegmentKind, loc: Double? = nil, snippet: String? = nil, excerpt: String? = nil,
                            daysAgo: Double, size: Int64) -> LookoutHit {
        LookoutHit(path: home + "/" + relative, kind: kind, folder: nil, score: score,
                   z: match == .words ? nil : score - 1, cosine: nil, coverage: match == .meaning ? 0 : 1,
                   keywordRank: match == .meaning ? nil : 1, match: match, segment: segment, segmentID: nil, loc: loc,
                   locEnd: loc, snippet: snippet,
                   excerpt: excerpt ?? snippet?.replacingOccurrences(of: "«", with: "")
                       .replacingOccurrences(of: "»", with: ""),
                   modified: Date.now.addingTimeInterval(-daysAgo * 86_400).timeIntervalSince1970, size: size,
                   info: [:])
    }
}

extension LookoutPanelModel {
    /// A preview panel at rest: inert clipboard and Lookout, `configure` sets the query, selection and pinned
    /// results. Typing in it never searches (`isPreview`).
    /// - Parameters:
    ///   - settings: Clipboard's settings; nil is on (`ClipboardSettings.previewOn`).
    ///   - recent: the newest clips while Clipboard is on; nil is `LookoutPanelPreviewData.recent`.
    static func preview(settings: ClipboardSettings? = nil, recent: [ClipSummary]? = nil, skipped: Int = 0,
                        configure: (LookoutPanelModel) -> Void = { _ in }) -> LookoutPanelModel {
        let settings = settings ?? .previewOn
        let recent = recent ?? LookoutPanelPreviewData.recent
        var counts = LookoutClipboard.SkipCounts()
        counts.markedPrivate = skipped
        let clipboard = LookoutClipboard.preview(settings: settings, recent: settings.isEnabled ? recent : [],
                                                 clipCount: recent.count, skipped: counts)
        let model = LookoutPanelModel(clipboard: clipboard, engine: .inert())
        model.isPreview = true
        model.previewLookoutStatus = .ready
        model.previewDetails = LookoutPanelPreviewData.details
        model.frontAppName = "TextEdit"
        model.phase = .shown
        configure(model)
        return model
    }

    /// Pins the "lindenstraße" results: clips, names and meaning in every section.
    func showPreviewResults() {
        query = "lindenstraße"
        clipResults = LookoutPanelPreviewData.clipResults
        previewNames = LookoutPanelPreviewData.names
        previewMeaning = LookoutPanelPreviewData.meaning
    }
}
#endif
