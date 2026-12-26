import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum EvolutionChatContextBuilder {
    private typealias C = EvolutionChatContextConstants

    static func context(
        verdictTitle: String,
        sentence: String,
        indicators: [IndicatorDumbbellData],
        outlook: RaceOutlook,
        countdownDays: Int?,
        cards: [MetricCardData],
        records: [PersonalRecord],
        zoneWeeks: [ZoneWeek],
        goals: [GoalSnapshot] = [],
        period: EvolutionChatPeriod? = nil,
        today: Day = .today()
    ) -> WorkoutChatContext {
        let indicatorLines = indicators.map { indicator in
            "\(indicator.name): \(indicator.todayText)"
                + (indicator.deltaText.map { String(format: C.deltaFormat, $0) } ?? "")
                + (indicator.goalText.map { String(format: C.goalFormat, $0) } ?? "") + "."
        }
        let prediction = outlook.today.map { String(format: C.predictionFormat, outlook.label, WorkoutFormat.clock($0)) }
        let goal = outlook.goalSeconds.map { String(format: C.raceGoalFormat, WorkoutFormat.clock($0)) }
        let countdown = countdownDays.map { String(format: C.countdownFormat, $0) }
        let facts = [verdictTitle + ".", sentence] + indicatorLines + [prediction, goal, countdown].compactMap { $0 } + GoalsChatFacts.lines(goals)
        let order = EvolutionConstants.cardKinds
        return WorkoutChatContext(
            copy: WorkoutChatConstants.evolutionCopy,
            title: WorkoutChatConstants.evolutionTitle,
            facts: facts.filter { !$0.isEmpty }.joined(separator: "\n"),
            blockLines: cards.sorted { (order.firstIndex(of: $0.kind) ?? 0) < (order.firstIndex(of: $1.kind) ?? 0) }.map(metricLine),
            similarLines: records.map { record in
                String(format: C.recordFormat, record.label, WorkoutFormat.clock(record.seconds), record.date.formatted(.dateTime.day().month(.abbreviated).year().locale(WorkoutConstants.locale)))
            },
            dayLine: zoneWeeks.isEmpty ? nil : zoneWeeks.suffix(C.zoneWeeks).map(zoneLine).joined(separator: "\n"),
            suggestions: WorkoutChatConstants.suggestionsEvolution,
            sharing: period.map { period in
                let shownZones = zoneWeeks.suffix(C.zoneWeeks)
                let shared = [
                    SharedFact.make(verdictTitle + ".", .runs(since: nil)), .make(sentence, .runs(since: nil)),
                    .make(prediction, .runs(since: CalculationHistory.predictionStart(on: today))), .make(goal), .make(countdown),
                    .make(shownZones.isEmpty ? nil : ChatSharingConstants.zonesPrefix + shownZones.map(zoneShares).joined(separator: ", ") + ".", .runs(since: shownZones.first?.start)),
                ] + zip(indicators, indicatorLines).map { indicator, line in
                    .make(line, .runs(since: CalculationHistory.indicatorStart(indicator.kind, on: period.comparison)))
                } + cards.filter { !C.bodyKinds.contains($0.kind) }.map { card in
                    .make(metricLine(card), .runs(since: period.windowStart.flatMap { CalculationHistory.metricStart(card.kind, from: $0) }))
                }
                return ChatSharedFacts.evolution(facts: shared, records: records, goals: goals, today: today)
            } ?? .none
        )
    }

    private static func metricLine(_ card: MetricCardData) -> String {
        let format = EvolutionConstants.metricFormats[card.kind]
        let value = { (number: Double?) in EvolutionText.value(number, format) }
        let stats = card.stats
        var parts = [
            String(format: C.currentFormat, value(stats.current)),
            String(format: C.averageFormat, value(stats.average)),
            String(format: C.rangeFormat, value(stats.minimum), value(stats.maximum)),
        ]
        if let change = EvolutionText.delta(stats.change, format) { parts.append(String(format: C.changeFormat, change)) }
        return (EvolutionConstants.metricNames[card.kind] ?? card.kind.rawValue) + ": " + parts.joined(separator: ", ")
    }

    private static func zoneShares(_ week: ZoneWeek) -> String {
        "(" + week.seconds.enumerated().map { index, seconds in "Z\(index + 1) \(Int((seconds / 60).rounded())) min" }.joined(separator: ", ") + ")"
    }

    private static func zoneLine(_ week: ZoneWeek) -> String {
        let zones = week.seconds.enumerated().map { index, seconds in "Z\(index + 1) \(Int((seconds / 60).rounded())) min" }
        return String(format: C.zoneWeekFormat, week.start.day, week.start.month) + zones.joined(separator: ", ")
    }
}
