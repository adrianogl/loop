import Foundation
import Insights
import LoopCore
import Narrative

enum EvolutionSummaryText {
    typealias C = EvolutionSummaryConstants
    private typealias V = EvolutionVolumeConstants

    static func headlinePrimary(_ verdictTitle: String) -> String {
        verdictTitle.hasSuffix(".") ? verdictTitle : verdictTitle + "."
    }

    static func shortChange(kind: MetricKind, stats: MetricStats) -> (text: String, trend: IndicatorTrend)? {
        guard let change = stats.change, let phrase = EvolutionText.change(kind: kind, stats: stats) else { return nil }
        let format = EvolutionConstants.metricFormats[kind]
        let text: String
        switch format {
        case .pace, .duration:
            let seconds = abs(change).rounded()
            text = seconds < EvolutionConstants.secondsPerMinute ? "\(Int(seconds))\(EvolutionConstants.nonBreakingSpace)s" : WorkoutListModel.clockText(seconds)
        case .number(let decimals, _):
            text = TodayText.decimal(abs(change), fractionDigits: decimals)
        case nil:
            return nil
        }
        return (text, phrase.trend)
    }

    static func achievementsCaption(challenge: PhaseChallenge?) -> String {
        guard let challenge else { return C.badges }
        return C.badges + C.joiner + String(format: C.challengeFormat, GamificationText.challengeDoneCount(challenge), challenge.ticks.count)
    }

    static func shownBadges(_ board: PlanBadgeBoard) -> [PlanBadge] {
        let earned = board.badges.filter { $0.earned != nil }.suffix(C.shownBadges)
        let missing = board.badges.filter { $0.earned == nil }.prefix(C.shownBadges - earned.count)
        return Array(earned) + missing
    }

    static func sessions(_ average: Double) -> String {
        TodayText.decimal(average, fractionDigits: average.rounded() == average ? 0 : 1)
    }

    static func raceCaption(day: Day, today: Day) -> String {
        let days = today.days(until: day)
        guard days > 0 else { return C.raceToday }
        return days == 1 ? String(format: C.raceTomorrowFormat, longDay(day)) : String(format: C.raceFormat, longDay(day), days)
    }

    static func goalCaption(_ goal: GoalSnapshot?) -> String {
        guard let goal else { return C.predictionToday }
        return goal.deadline.map { String(format: C.goalUntilFormat, longDay($0)) } ?? C.goalWithoutDate
    }

    static func remaining(today: Double, target: Double) -> String {
        let gap = (today - target).rounded()
        guard gap != 0 else { return C.onTarget }
        return String(format: gap > 0 ? C.remainingFormat : C.beyondTargetFormat, seconds(abs(gap)))
    }

    static func predictionChange(_ change: Double?) -> (text: String, trend: DSTrend)? {
        guard let change = change?.rounded() else { return nil }
        return (seconds(abs(change)), change == 0 ? .same : change < 0 ? .better : .worse)
    }

    static func volumeCaption(span: EvolutionVolumeSpan, average: Double?) -> String {
        let recent = V.recentFormats[span] ?? ""
        return average.map { String(format: V.averageFormat, recent, TodayText.decimal($0, fractionDigits: 0)) } ?? recent
    }

    static func volumeChange(_ summary: EvolutionVolumeSummary) -> (text: String, trend: DSTrend)? {
        guard let average = summary.average else { return nil }
        let change = summary.recent.rounded() - average.rounded()
        return (kilometers(abs(change)), change == 0 ? .same : change > 0 ? .better : .worse)
    }

    static func kilometers(_ value: Double) -> String {
        String(format: V.kilometersFormat, TodayText.decimal(value, fractionDigits: 0))
    }

    static func barValue(_ value: Double, planned: Double?) -> String {
        guard let planned else { return kilometers(value) }
        return String(format: V.plannedFormat, TodayText.decimal(value, fractionDigits: 0), TodayText.decimal(planned, fractionDigits: 0))
    }

    static func shortDay(_ day: Day) -> String { "\(day.day)/\(day.month)" }

    static func month(_ day: Day) -> String {
        formatted(day, V.monthFormat).replacingOccurrences(of: ".", with: "")
    }

    static func monthAndYear(_ day: Day) -> String { "\(month(day)) \(day.year % 100)" }

    private static func longDay(_ day: Day) -> String { formatted(day, C.raceDayFormat) }

    private static func seconds(_ value: Double) -> String {
        value < EvolutionConstants.secondsPerMinute ? "\(Int(value))\(EvolutionConstants.nonBreakingSpace)s" : WorkoutListModel.clockText(value)
    }

    private static func formatted(_ day: Day, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = WorkoutConstants.locale
        formatter.dateFormat = format
        return formatter.string(from: day.chartDate)
    }
}
