import Foundation
import Metrics
import WorkoutAnalysis

public struct TemplateInsightNarrator: InsightNarrator {
    public init() {}

    public func readinessSentence(_ breakdown: ReadinessBreakdown, verdict: ReadinessVerdict) async -> String {
        Self.readinessSentence(breakdown, verdict: verdict)
    }

    public func overallSentence(_ facts: OverallFacts) async -> String {
        Self.overallSentence(facts)
    }

    public static func readinessSentence(_ breakdown: ReadinessBreakdown, verdict: ReadinessVerdict) -> String {
        typealias Constants = InsightNarrativeConstants
        let phrase = Constants.verdictPhrases[verdict] ?? ""
        let head = "\(Constants.readinessPrefix) \(breakdown.score)\(Constants.separator)\(phrase)"
        guard let reason = readinessReason(breakdown) else { return head + "." }
        return "\(head). \(reason)"
    }

    public static func readinessReason(_ breakdown: ReadinessBreakdown) -> String? {
        typealias Constants = InsightNarrativeConstants
        let top = breakdown.factors
            .compactMap { factor in factor.points.map { (factor.component, $0) } }
            .filter { $0.1 != 0 }
            .sorted { abs($0.1) > abs($1.1) }
            .prefix(Constants.topFactorCount)
        guard let first = top.first else { return nil }
        let head = capitalized(name(first.0))
        guard top.count > 1, let second = top.last else { return "\(head) \(direction(first.1)) \(Constants.normalSuffix)." }
        if (first.1 > 0) == (second.1 > 0) {
            return "\(head)\(Constants.joiner)\(name(second.0)) \(direction(first.1)) \(Constants.normalSuffix)."
        }
        return "\(head) \(direction(first.1)) \(Constants.normalSuffix), \(name(second.0)) \(direction(second.1))."
    }

    public static func overallSentence(_ facts: OverallFacts) -> String {
        typealias Constants = InsightNarrativeConstants
        var text: String
        switch facts.verdict {
        case .better: text = String(format: Constants.overallBetter, facts.improved, facts.total)
        case .stable: text = ""
        case .worse: text = String(format: Constants.overallWorse, facts.worsened, facts.total)
        }
        if let note = facts.worsenedNote, !note.isEmpty {
            text += " " + note
        }
        if let gap = facts.goalGapSeconds {
            text += goalGap(gap)
        }
        return text.trimmingCharacters(in: .whitespaces)
    }

    static func goalGap(_ gap: Double) -> String {
        typealias Constants = InsightNarrativeConstants
        let seconds = abs(gap.rounded())
        guard seconds > 0 else { return Constants.goalReachedSuffix }
        let amount = seconds < 60 ? String(format: Constants.gapSecondsFormat, Int(seconds)) : WorkoutFormat.clock(seconds)
        return String(format: gap > 0 ? Constants.goalGapSuffix : Constants.goalAheadSuffix, amount)
    }

    private static func name(_ component: ReadinessComponent) -> String {
        InsightNarrativeConstants.componentNames[component] ?? component.rawValue
    }

    private static func direction(_ points: Double) -> String {
        points > 0 ? InsightNarrativeConstants.aboveNormal : InsightNarrativeConstants.belowNormal
    }

    private static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}

public func morningNotificationText(_ breakdown: ReadinessBreakdown, verdict: ReadinessVerdict) -> String {
    TemplateInsightNarrator.readinessSentence(breakdown, verdict: verdict)
}
