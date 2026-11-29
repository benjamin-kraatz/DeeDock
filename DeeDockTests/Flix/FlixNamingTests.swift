import Foundation
import Testing
@testable import DeeDock

/// Names that need a caption, and safe rename suggestions.
struct FlixNamingTests {
    // MARK: Cryptic names

    @Test(arguments: ["Screenshot 2026-11-20 at 21.18.png", "IMG_4821.HEIC", "document (3).pdf", "a3f9c2e1b4d5e6f7.pdf",
                      "20261120_143000.jpg", "Untitled.txt", "Bildschirmfoto 2026-11-20 um 09.12.04.png"])
    func crypticNames(_ name: String) {
        #expect(FlixFileNaming.isCryptic(name))
    }

    @Test(arguments: ["Invoice-2026-11.pdf", "Signed contract.pdf", "Oak & Ash quote.pdf", "Launch deck.key"])
    func meaningfulNames(_ name: String) {
        #expect(!FlixFileNaming.isCryptic(name))
    }

    // MARK: Rename suggestions

    @Test func renameKeepsTheExtensionAndCleansCharacters() {
        #expect(FlixFileNaming.sanitizedName("Oak & Ash – Packaging quote", keepingExtensionOf: "document (3).pdf")
                == "Oak & Ash – Packaging quote.pdf")
        #expect(FlixFileNaming.sanitizedName("Q3: Budget/Plan", keepingExtensionOf: "scan.pdf") == "Q3 Budget Plan.pdf")
        #expect(FlixFileNaming.sanitizedName("..hidden  name.", keepingExtensionOf: "IMG_1.png") == "hidden name.png")
        #expect(FlixFileNaming.sanitizedName("Report.PDF", keepingExtensionOf: "x.pdf") == "Report.pdf")
    }

    @Test func renameAvoidsCollisionsAndNoOps() {
        #expect(FlixFileNaming.sanitizedName("Report", keepingExtensionOf: "scan.pdf", taken: ["Report.pdf", "report 2.pdf"])
                == "Report 3.pdf")
        #expect(FlixFileNaming.sanitizedName("Report", keepingExtensionOf: "Report.pdf") == nil)
        #expect(FlixFileNaming.sanitizedName("///", keepingExtensionOf: "scan.pdf") == nil)
        let long = String(repeating: "word ", count: 40)
        let name = FlixFileNaming.sanitizedName(long, keepingExtensionOf: "scan.pdf")
        #expect(name.map { ($0 as NSString).deletingPathExtension.count <= FlixFileNaming.maximumStemLength } == true)
    }
}
