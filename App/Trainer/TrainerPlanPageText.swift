import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerPlanPageText {
    private typealias C = TrainerPlanPageConstants

    static let sentenceJoiner = ". "
    static let goalCard = "Meta"
    static let todayTitle = "Hoje"
    static let nextTitle = "Próximo"
    static let cycleWeeks = "Semanas do ciclo"
    static let changesLane = "O que mudou no plano"
    static let volumeDone = "Volume feito"
    static let suggestion = "Próximo ciclo"
    static let thisWeek = "Esta semana"
    static let noRunInPlan = "Sem corrida no plano"
    static let dash = "–"
    static let noPlanHeadline = "Sem plano de corrida."
    static let noPlanSecondary = "A força da semana continua aqui."
    static let doneHint = "Os treinos feitos estão em Mês."
    static let thresholdOnTrack = "✓ no ritmo"
    static let goalLane = "Objetivo"
    static let weekNotFound = "Esta semana não está mais no plano."

    static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    static func warning(_ text: String) -> String {
        C.warningMark + text
    }

    static func goalCaption(weeksLeft: Int?) -> String {
        guard let weeksLeft else { return goalCard }
        return goalCard + C.separator + (weeksLeft == 1 ? C.oneWeekLeft : String(format: C.weeksLeftFormat, weeksLeft))
    }

    static func weekHeadline(index: Int?) -> String {
        index.map { String(format: C.weekFormat, $0) } ?? C.weekFallback
    }

    static func weekHeadline(_ week: TrainerWeek?) -> String {
        guard let week, week.number == nil else { return weekHeadline(index: week?.number) }
        return week.easyOnly ? TrainerRenewalChoiceText.easyWeekName + C.period : C.entryDays
    }

    static func weekEyebrow(index: Int?, total: Int, cells: [TrainerWeekCell], race: String?) -> String? {
        let parts = [TrainerText.weekProgress(index.map { String(format: C.weekProgressFormat, $0, total) }, cells: cells), race].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: C.separator)
    }

    static func thresholdLine(current: Double, needed: Double) -> String {
        String(format: C.thresholdLineFormat, WorkoutFormat.clock(current), WorkoutFormat.clock(needed))
    }

    static func thresholdGap(current: Double, needed: Double) -> String? {
        let gap = Int(current.rounded()) - Int(needed.rounded())
        return gap > 0 ? String(format: C.thresholdGapFormat, gap) : nil
    }

    static func version(_ version: TrainerVersion) -> String {
        String(format: C.versionFormat, version.number, TrainerText.dayMonth(version.createdAt))
    }

    static func endedCaption(weeks: Int) -> String {
        String(format: C.endedFormat, weeks)
    }

    static func endedSecondary(_ review: TrainerCycleReview, goalMeters: Double?) -> String? {
        guard let value = TrainerCycleText.resultValue(review, goalMeters: goalMeters) else { return nil }
        let caption = TrainerCycleText.resultCaption(review, goalMeters: goalMeters)
        return [value, caption].compactMap { $0 }.joined(separator: C.captionJoiner) + C.period
    }

    static func strengthSessions(_ count: Int) -> String {
        String(format: C.strengthSessionsFormat, count)
    }

    static func strengthWeekTitle(_ today: Day) -> String {
        let start = today.weekStart
        return C.strengthPrefix + TrainerText.weekTitle(index: nil, start: start).replacingOccurrences(of: C.weekOfPrefix, with: "")
    }

    static func weekCellTitle(_ cell: TrainerWeekCell) -> String {
        cell.start.map(weekRange) ?? cell.title
    }

    static func weekRange(_ start: Day) -> String {
        TrainerText.weekTitle(index: nil, start: start).replacingOccurrences(of: C.weekOfPrefix, with: "")
    }

    static func weekSubheadline(_ start: Day) -> String {
        (weekRange(start) + C.period).replacingOccurrences(of: C.space, with: C.noBreakSpace)
    }
}
