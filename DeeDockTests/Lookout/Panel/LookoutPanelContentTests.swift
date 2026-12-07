import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
import UniformTypeIdentifiers
@testable import DeeDock

/// The Lookout panel's list assembly and key map: what shows in which section, and which key does what.
struct LookoutPanelContentTests {
    private func clip(_ id: ClipID, _ kind: ClipKind) -> ClipSummary {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        return ClipSummary(id: id, kind: kind, preview: kind == .picture ? "" : "Clip \(id)", ocrPreview: nil,
                           source: ClipboardSource(bundleID: nil, name: "Notes"), copiedAt: date, firstCopiedAt: date,
                           isPinned: false, length: 6, isTruncated: false,
                           pixelSize: kind == .picture ? .init(width: 10, height: 10) : nil, pictureURL: nil,
                           thumbnailURL: nil, hasVector: true)
    }

    private func file(_ path: String, type: UTType = .pdf) -> HubFileItem {
        HubFileItem(url: URL(filePath: path), name: URL(filePath: path).lastPathComponent, isDirectory: false,
                    isPackage: false, isHidden: false, contentType: type, byteSize: 1, modified: nil, created: nil,
                    volumeIdentifier: nil, kindDescription: "PDF")
    }

    private func hit(_ path: String, kind: FileKind = .pdf) -> LookoutHit {
        LookoutHit(path: path, kind: kind, folder: nil, score: 2, z: 1, cosine: nil, coverage: 0, keywordRank: nil,
                   match: .meaning, segment: .page, segmentID: nil, loc: nil, locEnd: nil, snippet: nil, excerpt: nil,
                   modified: nil, size: nil, info: [:])
    }

    @Test("A file found by name and by meaning shows once, and Clipboard off swaps clips for the promo")
    func sections() {
        var clips = ClipSearchResults()
        clips.hits = [ClipHit(clip: clip(1, .text), score: 3, match: .both),
                      ClipHit(clip: clip(2, .picture), score: 1, match: .meaning)]
        clips.strongCount = 1
        var input = LookoutPanelContent.Input()
        input.isEmptyQuery = false
        input.clipboard = .on
        input.clips = clips
        input.names = [file("/tmp/Lease.pdf")]
        input.meaningStrong = [hit("/tmp/Lease.pdf"), hit("/tmp/Plan.png", kind: .image)]

        let content = LookoutPanelContent.assemble(input)
        #expect(content.sections.map(\.kind) == [.clipboard, .names, .meaning])
        #expect(content.sections[0].strong.map(\.id) == [.clip(1)] && content.sections[0].weak.map(\.id) == [.clip(2)])
        #expect(content.sections[2].strong.map(\.id) == [.file(LookoutPanelItem.standardPath(URL(filePath: "/tmp/Plan.png")))])
        #expect(content.counts == [.all: 4, .clipboard: 2, .files: 2, .pictures: 2])

        input.scope = .pictures
        let pictures = LookoutPanelContent.assemble(input)
        #expect(pictures.rows(expanded: [.clipboard]).map(\.id)
            == [.clip(2), .file(LookoutPanelItem.standardPath(URL(filePath: "/tmp/Plan.png")))])

        input.scope = .all
        input.clipboard = .off
        let off = LookoutPanelContent.assemble(input)
        #expect(off.showsClipboardPromo)
        #expect(off.sections.map(\.kind) == [.names, .meaning])
        #expect(off.counts?[.all] == 2)
    }

    @Test("Names stop at eight rows; a file past them found by meaning still lists there")
    func namesAreCapped() {
        var input = LookoutPanelContent.Input()
        input.isEmptyQuery = false
        input.names = (0..<200).map { file("/tmp/Name \($0).pdf") }
        input.meaningStrong = [hit("/tmp/Name 20.pdf")]

        let content = LookoutPanelContent.assemble(input)
        #expect(content.sections.first { $0.kind == .names }?.strong.count == LookoutPanelContent.nameCount)
        #expect(content.sections.first { $0.kind == .meaning }?.strong.count == 1)
        #expect(content.counts?[.files] == LookoutPanelContent.nameCount + 1)
    }

    @Test("The Pictures count matches what the Pictures scope lists")
    func picturesCountMatchesItsScope() {
        var input = LookoutPanelContent.Input()
        input.isEmptyQuery = false
        // Eight documents come first, so the picture is outside All's names but among the Pictures scope's.
        input.names = (0..<8).map { file("/tmp/Doc \($0).pdf") } + [file("/tmp/Photo.jpg", type: .jpeg)]
        input.meaningStrong = [hit("/tmp/Photo.jpg", kind: .image)]

        let all = LookoutPanelContent.assemble(input)
        input.scope = .pictures
        let pictures = LookoutPanelContent.assemble(input)
        let listed = pictures.sections.reduce(0) { $0 + $1.strong.count + $1.weak.count }
        #expect(all.counts?[.pictures] == listed)
        #expect(listed == 1)
    }

    @Test("Keys: the sheet takes ↩ and Esc, ⌫ removes a chip only in an empty field, ⌘C leaves selected text alone")
    func keys() {
        typealias Router = LookoutPanelKeyRouter
        let clipSelected = Router.Context(selection: .clip(isPicture: false))
        #expect(Router.command(keyCode: UInt16(kVK_Escape), modifiers: [],
                               context: .init(sheetShown: true)) == .dismissSheet)
        #expect(Router.command(keyCode: UInt16(kVK_DownArrow), modifiers: [], context: .init(sheetShown: true)) == nil)
        #expect(Router.command(keyCode: UInt16(kVK_Delete), modifiers: [],
                               context: .init(hasChip: true, fieldIsEmpty: true)) == .removeChip)
        #expect(Router.command(keyCode: UInt16(kVK_Delete), modifiers: [],
                               context: .init(hasChip: true, fieldIsEmpty: false)) == nil)
        #expect(Router.command(keyCode: UInt16(kVK_ANSI_C), modifiers: .command, context: clipSelected) == .copy)
        var withSelection = clipSelected
        withSelection.fieldHasSelection = true
        #expect(Router.command(keyCode: UInt16(kVK_ANSI_C), modifiers: .command, context: withSelection) == nil)
        #expect(Router.command(keyCode: UInt16(kVK_ANSI_P), modifiers: .control, context: clipSelected) == nil)
        #expect(Router.command(keyCode: UInt16(kVK_Return), modifiers: .option, context: .init()) == .pasteAnswer)
        // While an input method composes, its keys reach it instead of the panel.
        var composing = clipSelected
        composing.fieldIsComposing = true
        #expect(Router.command(keyCode: UInt16(kVK_Return), modifiers: [], context: composing) == nil)
        #expect(Router.command(keyCode: UInt16(kVK_Escape), modifiers: [], context: composing) == nil)
        #expect(Router.command(keyCode: UInt16(kVK_DownArrow), modifiers: [], context: composing) == nil)
    }

    @Test("Search with This: a text clip finds files by its words, a picture clip or a file by similarity")
    func chipFileSearch() {
        // The panel starts and lists the same search from this, so a text clip's file matches show.
        #expect(!LookoutPanelChip.clip(clip(1, .text)).searchesFilesBySimilarity)
        #expect(LookoutPanelChip.clip(clip(2, .picture)).searchesFilesBySimilarity)
        #expect(LookoutPanelChip.file(file("/tmp/Lease.pdf"), segmentID: nil, isPicture: false).searchesFilesBySimilarity)
    }
}
