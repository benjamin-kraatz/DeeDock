import Foundation

/// Spots obvious secrets in copied text, so they're skipped like a copy an app marked as concealed. Local and
/// pattern-based; nothing leaves the Mac.
///
/// Deliberately narrow: private keys, vendor token shapes (AWS, GitHub, Slack, Stripe, `sk-` API keys, Google,
/// GitLab), JSON Web Tokens, and `password=`-style assignments. Shapes that also fit ordinary text are left out (card
/// numbers collide with IBANs, "random-looking" strings with IDs and hashes), because a false positive silently loses
/// something the person meant to keep. It can miss secrets; password managers mark their copies as concealed, and
/// those are never read at all (`ClipboardCaptureRules`).
nonisolated enum ClipboardSecretDetector {
    /// Vendor token shapes.
    static let tokenPatterns = [
        #"\bAKIA[0-9A-Z]{16}\b"#,
        #"\bgh[pousr]_[A-Za-z0-9]{36,}"#,
        #"\bgithub_pat_[A-Za-z0-9_]{22,}"#,
        #"\bxox[abprs]-[A-Za-z0-9-]{10,}"#,
        #"\b[rs]k_(live|test)_[A-Za-z0-9]{16,}"#,
        #"\bsk-[A-Za-z0-9_-]{20,}"#,
        #"\bAIza[0-9A-Za-z_-]{35}\b"#,
        #"\bglpat-[A-Za-z0-9_-]{20,}"#,
    ]

    static let privateKeyPattern = #"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----"#
    static let webTokenPattern = #"\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}"#
    static let assignmentPattern =
        #"(?i)\b(password|passwd|pwd|passwort|kennwort|secret|api[_-]?key|access[_-]?token|client[_-]?secret)\b\s*[:=]\s*\S{4,}"#

    /// True when `text` looks like it carries a secret. Only the first `ClipboardLimits.maximumTextCharacters` are
    /// looked at, as only those would be kept.
    static func containsSecret(_ text: String) -> Bool {
        let sample = String(text.prefix(ClipboardLimits.maximumTextCharacters))
        if matches(sample, privateKeyPattern) { return true }
        if tokenPatterns.contains(where: { matches(sample, $0) }) { return true }
        if matches(sample, webTokenPattern) { return true }
        return matches(sample, assignmentPattern)
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }
}
