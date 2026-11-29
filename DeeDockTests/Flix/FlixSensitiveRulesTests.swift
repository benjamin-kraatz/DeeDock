import Foundation
import Testing
@testable import DeeDock

/// The sensitive file guard's text rules.
struct FlixSensitiveRulesTests {
    // MARK: Sensitive rules

    @Test func passportMachineReadableZoneIsAnID() {
        let text = """
        PASSPORT
        P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<
        L898902C36UTO7408122F1204159ZE184226B<<<<<10
        """
        #expect(FlixSensitiveRules.kind(forText: text) == .identity)
    }

    @Test func twoIDWordsAreAnID() {
        #expect(FlixSensitiveRules.kind(forText: "Personalausweis\nGeburtsdatum 12.08.1974\nStaatsangehörigkeit DEUTSCH") == .identity)
        // One word alone is ordinary mail.
        #expect(FlixSensitiveRules.kind(forText: "Remember to renew your passport before the trip.") == nil)
    }

    @Test func validIBANsAreBankDetails() {
        #expect(FlixSensitiveRules.kind(forText: "Please pay to DE89 3704 0044 0532 0130 00 by Friday") == .bank)
        #expect(FlixSensitiveRules.kind(forText: "IBAN: GB82WEST12345698765432") == .bank)
        // An invoice prints the account to pay; that alone doesn't make it sensitive.
        #expect(FlixSensitiveRules.kind(forText: "Rechnung 4711\nIBAN DE89 3704 0044 0532 0130 00\nBIC COBADEFFXXX") == nil)
        // Same shape, wrong check digits.
        #expect(!FlixSensitiveRules.containsValidIBAN("Order DE00 3704 0044 0532 0130 00"))
    }

    /// Apple Intelligence's reading settles the rules' guess; a secret the rules found stays one.
    @Test func theDocumentKindSettlesTheVerdict() {
        #expect(FlixSensitiveRules.verdict(rules: .bank, documentKind: .invoice) == nil)
        #expect(FlixSensitiveRules.verdict(rules: nil, documentKind: .bankStatement) == .bank)
        #expect(FlixSensitiveRules.verdict(rules: .secret, documentKind: .letter) == .secret)
    }

    @Test func accountWordsAndCardsAreBankDetails() {
        #expect(FlixSensitiveRules.kind(forText: "Account number 12345678\nRouting number 021000021") == .bank)
        #expect(FlixSensitiveRules.kind(forText: "Card 4111 1111 1111 1111 exp 12/29") == .bank)
        #expect(FlixSensitiveRules.kind(forText: "Card 4111 1111 1111 1112 exp 12/29") == nil)
        // "bic" only as a word: "bicycle" does not count.
        #expect(FlixSensitiveRules.kind(forText: "bicycle iban") == nil)
    }

    @Test func keysAndPasswordFilesAreSecrets() {
        #expect(FlixSensitiveRules.kind(forText: "-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnNzaC1r") == .secret)
        #expect(FlixSensitiveRules.kind(forText: "-----BEGIN CERTIFICATE-----\nMIID") == .secret)
        #expect(FlixSensitiveRules.kind(forFileName: "server.pem") == .secret)
        #expect(FlixSensitiveRules.kind(forFileName: "Vault.kdbx") == .secret)
        #expect(FlixSensitiveRules.kind(forFileName: "id_ed25519") == .secret)
        #expect(FlixSensitiveRules.kind(forFileName: "Passwords 2026.txt") == .secret)
        #expect(FlixSensitiveRules.kind(forFileName: "Quarterly report.pdf") == nil)
    }

    @Test func ordinaryTextIsNotSensitive() {
        #expect(FlixSensitiveRules.kind(forText: "Meeting notes: ship Flix Files, review the dock tile, invoice #4411") == nil)
        #expect(FlixSensitiveRules.kind(forText: "") == nil)
    }
}
