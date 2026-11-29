import Foundation
import Testing
import UniformTypeIdentifiers
@testable import DeeDock

/// What keeps Flix from reaching places it must not: symbolic links into protected folders, and
/// HTML imports. Uses a temporary folder that stands in for the home folder; nothing outside it is
/// touched.
@Suite(.serialized)
struct FlixFileSafetyTests {
    /// A fresh home with Documents (protected) and Projects (not), resolved so `/var` and
    /// `/private/var` spell it the same way the walk does.
    private func makeHome() throws -> URL {
        let base = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appending(path: "FlixFileSafety-\(UUID().uuidString)", directoryHint: .isDirectory)
        for folder in ["Documents/Work", "Projects"] {
            try FileManager.default.createDirectory(at: base.appending(path: folder), withIntermediateDirectories: true)
        }
        try Data("secret".utf8).write(to: base.appending(path: "Documents/tax.pdf"))
        try Data("work".utf8).write(to: base.appending(path: "Documents/Work/plan.pdf"))
        try Data("code".utf8).write(to: base.appending(path: "Projects/main.swift"))
        return base
    }

    private func link(_ path: String, to target: String, in home: URL) throws {
        try FileManager.default.createSymbolicLink(atPath: home.appending(path: path).path, withDestinationPath: target)
    }

    // MARK: Symbolic links

    @Test func linksIntoProtectedFoldersAreNotReadable() throws {
        let home = try makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try link("Projects/docs", to: home.appending(path: "Documents").path, in: home)
        try link("Projects/tax.pdf", to: "../Documents/tax.pdf", in: home)
        try link("Projects/loop", to: "loop", in: home)
        let policy = FlixReadPolicy(home: home.path, allowedRoots: [])
        #expect(policy.canRead(home.appending(path: "Projects/main.swift").path))
        // The spelling is unprotected; what the links lead to is not.
        #expect(!policy.canRead(home.appending(path: "Projects/docs/tax.pdf").path))
        #expect(!policy.canRead(home.appending(path: "Projects/tax.pdf").path))
        #expect(!policy.canRead(home.appending(path: "Projects/loop").path))
        // A path that does not exist yet is judged by its spelling.
        #expect(policy.canRead(home.appending(path: "Projects/new.swift").path))
    }

    @Test func linksIntoAllowedFoldersStayReadable() throws {
        let home = try makeHome()
        defer { try? FileManager.default.removeItem(at: home) }
        try link("Projects/work", to: home.appending(path: "Documents/Work").path, in: home)
        let policy = FlixReadPolicy(home: home.path, allowedRoots: [home.appending(path: "Documents/Work").path])
        #expect(policy.canRead(home.appending(path: "Projects/work/plan.pdf").path))
        #expect(policy.canRead(home.appending(path: "Documents/Work/plan.pdf").path))
        #expect(!policy.canRead(home.appending(path: "Documents/tax.pdf").path))
        // Climbing out of the allowed folder through the link reaches Documents itself.
        #expect(!policy.canRead(home.appending(path: "Projects/work/../tax.pdf").path))
    }

    // MARK: Moves and Undo

    // MARK: Imports

    @Test func htmlAndWebArchivesAreNeverImported() {
        for type in [UTType.html, .webArchive] {
            #expect(!FlixDocumentImport.isText(type))
            #expect(FlixDocumentImport.documentType(for: type) == nil)
        }
        #expect(FlixDocumentImport.isText(.rtf))
        #expect(FlixDocumentImport.documentType(for: .rtf) == .rtf)
        #expect(FlixDocumentImport.documentType(for: UTType("org.openxmlformats.wordprocessingml.document")!) == .officeOpenXML)
    }
}
