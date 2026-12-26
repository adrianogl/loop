import Foundation

public enum CoachFeedback {
    public static func accepts(_ text: String, facts: [String], maxCharacters: Int) -> Bool {
        let source = facts.joined(separator: "\n")
        return !text.isEmpty
            && text.count <= maxCharacters
            && !CoachFeedbackConstants.forbidden.contains { text.contains($0) }
            && Set(NarrativeCheck.numbers(in: text)).isSubset(of: Set(NarrativeCheck.numbers(in: source)))
            && !NarrativeCheck.addsTimeUnit(withoutOrdinalSecond(text), source: source)
            && !addsClaim(text, source: source)
            && !spellsCount(text)
    }

    private static func withoutOrdinalSecond(_ text: String) -> String {
        text.replacingOccurrences(of: CoachFeedbackConstants.ordinalSecond, with: "", options: [.regularExpression, .caseInsensitive])
    }

    private static func spellsCount(_ text: String) -> Bool {
        let written = folded(text)
        return CoachFeedbackConstants.spelledCounts.contains { written.range(of: $0, options: .regularExpression) != nil }
    }

    private static func addsClaim(_ text: String, source: String) -> Bool {
        let written = folded(text)
        let known = folded(source)
        return CoachFeedbackConstants.backedClaims.contains { mentions(written, $0) && !mentions(known, $0) }
    }

    private static func mentions(_ text: String, _ claim: String) -> Bool {
        text.split { !$0.isLetter }.contains { $0.hasPrefix(claim) }
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
