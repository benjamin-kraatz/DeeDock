import Foundation
import Testing
@testable import DeeDock

/// Noise rules.
struct FlixRulesTests {
    // MARK: Noise

    @Test(arguments: [
        ("/Users/x/Downloads/brand-kit.zip.download", FlixNoiseRules.Reason.partialDownload),
        ("/Users/x/Downloads/movie.mp4.crdownload", .partialDownload),
        ("/Users/x/Documents/~$Report.docx", .autosave),
        ("/Users/x/Documents/Budget.numbers.sb-2f1a9c", .autosave),
        ("/Users/x/Code/main.swift.swp", .autosave),
        ("/Users/x/Projects/App/build/Release/App.o", .buildProduct),
        ("/Users/x/Library/Developer/Xcode/DerivedData/App/Info.plist", .buildProduct),
        ("/Users/x/web/node_modules/left-pad/index.js", .buildProduct),
        ("/private/var/folders/ab/T/item.png", .temporary),
        ("/Users/x/Desktop/.DS_Store", .temporary),
    ])
    func noiseIsRecognized(path: String, reason: FlixNoiseRules.Reason) {
        #expect(FlixNoiseRules.reason(forPath: path) == reason)
    }

    @Test(arguments: ["/Users/x/Documents/Build plans.pdf", "/Users/x/Documents/Build/Report.pdf",
                      "/Users/x/Desktop/Screenshot 2026-11-20 at 21.18.png", "/Users/x/Downloads/Invoice.pdf",
                      "/Users/x/Documents/target/notes.txt"])
    func ordinaryFilesAreNotNoise(path: String) {
        #expect(FlixNoiseRules.reason(forPath: path) == nil)
    }

    @Test func partialDownloadsKnowTheirFinishedName() {
        #expect(FlixNoiseRules.completedPath(ofPartial: "/d/Report.pdf.crdownload") == "/d/Report.pdf")
        #expect(FlixNoiseRules.completedPath(ofPartial: "/d/Report.pdf") == nil)
        #expect(FlixNoiseRules.completedPath(ofPartial: "/d/blob.part") == nil)
    }
}
