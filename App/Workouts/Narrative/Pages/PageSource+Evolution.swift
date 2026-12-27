import Foundation
import Insights
import LoopCore

struct EvolutionPageInput: Equatable {
    let week: Day
    let period: MetricPeriod
    let indicators: [IndicatorDumbbellData]
    let volume: EvolutionVolumeSummary
    let strengthWeeks: [EvolutionStrengthWeek]
    let zoneShift: ZoneShift?
    let today: Day
    let windowStart: Day?
    let firstWeek: Day?
    let isOpening: Bool
}

extension PageSource {
    private typealias C = EvolutionPageConstants

    static func closedWeek(today: Day, published: Day?) -> Day {
        let previous = today.weekStart.adding(days: -C.daysPerWeek)
        return published.map { $0.adding(days: -C.daysPerWeek) }.map { $0 <= today ? max($0, previous) : previous } ?? previous
    }

    static func evolution(_ input: EvolutionPageInput, history: SharedHistory?) -> PageSource {
        let history = input.isOpening ? history : nil
        let sendsIndicator = history.map { history in input.indicators.contains { history.sharesRuns(since: start(of: $0, input)) } } ?? false
        var source = PageSource(kind: .evolution, key: input.week.iso, version: input.period.rawValue, canSend: sendsIndicator)
        source.topics = Array(topics(input).prefix(PageTextConstants.topicCount))
        source.facts = history.map { $0.shared(facts(input, history: $0)) } ?? []
        return source
    }

    private static func closed(_ volume: EvolutionVolumeSummary) -> [Double] { volume.bars.dropLast().map(\.kilometers) }

    private static func averages(_ volume: EvolutionVolumeSummary) -> (first: Double, last: Double, weeks: Int)? {
        let weeks = closed(volume)
        guard weeks.count >= C.minimumVolumeWeeks else { return nil }
        let count = min(C.trendWeeks, weeks.count / 2)
        return (weeks.prefix(count).reduce(0, +) / Double(count), weeks.suffix(count).reduce(0, +) / Double(count), count)
    }

    private static func topics(_ input: EvolutionPageInput) -> [SummaryTopic] {
        let ordered = C.priority.compactMap { kind in input.indicators.first { $0.kind == kind } }
        let better = ordered.filter { $0.trend == .better }.compactMap { change($0, mark: .standout, titles: C.betterTitles) }
        let worse = ordered.filter { $0.trend == .worse }.compactMap { change($0, mark: .attention, titles: C.worseTitles) }
        let others = [volume(input.volume), worse.first, strength(input.strengthWeeks), zones(input.zoneShift)].compactMap { $0 }
        return Array(better.prefix(1)) + others + better.dropFirst() + worse.dropFirst()
    }

    private static func change(_ data: IndicatorDumbbellData, mark: SummaryTopicMark, titles: [IndicatorKind: String]) -> SummaryTopic? {
        guard let title = titles[data.kind], data.then != nil else { return nil }
        return SummaryTopic(mark: mark, title: title, detail: String(format: C.changeDetailFormat, data.name, value(data.then, data.kind), value(data.today, data.kind)))
    }

    private static func volume(_ volume: EvolutionVolumeSummary) -> SummaryTopic? {
        guard let averages = averages(volume), averages.first > 0 else { return nil }
        let share = averages.last / averages.first - 1
        let isStable = abs(share) < C.volumeShare
        return SummaryTopic(
            mark: isStable || share > 0 ? .good : .attention, title: isStable ? C.volumeSame : share > 0 ? C.volumeUp : C.volumeDown,
            detail: String(format: C.volumeDetailFormat, whole(averages.first), whole(averages.last))
        )
    }

    private static func strength(_ weeks: [EvolutionStrengthWeek]) -> SummaryTopic? {
        guard !weeks.isEmpty else { return nil }
        let average = EvolutionSummaryText.sessions(EvolutionStrengthWeek.average(weeks))
        return SummaryTopic(mark: .good, title: C.strengthTitle, detail: String(format: C.strengthDetailFormat, average))
    }

    private static func zones(_ shift: ZoneShift?) -> SummaryTopic? {
        guard let shift else { return nil }
        let isEasy = shift.easyNow >= C.easyShare
        return SummaryTopic(mark: isEasy ? .good : .attention, title: isEasy ? C.zonesTitle : C.zonesHardTitle, detail: String(format: C.zonesDetailFormat, percent(shift.easyNow)))
    }

    private static func start(of data: IndicatorDumbbellData, _ input: EvolutionPageInput) -> Day? {
        input.windowStart.flatMap { CalculationHistory.indicatorStart(data.kind, on: $0) }
    }

    private static func facts(_ input: EvolutionPageInput, history: SharedHistory) -> [SharedFact] {
        let weekly = FactHistory.runs(since: input.firstWeek)
        var facts = [SharedFact.make(EvolutionConstants.verdictReferences[input.period].map { String(format: C.periodFormat, $0) })]
        facts += input.indicators.filter { $0.today != nil }.map { data in
            let line = data.then == nil
                ? String(format: C.currentFormat, data.name, value(data.today, data.kind))
                : String(format: C.indicatorFormat, data.name, value(data.then, data.kind), value(data.today, data.kind), [C.trends[data.trend], data.deltaText].compactMap { $0 }.joined(separator: ", "))
            return .make(line, .runs(since: start(of: data, input)))
        }
        let weeks = closed(input.volume)
        facts.append(.make(weeks.isEmpty ? nil : String(format: C.volumeFormat, weeks.map(whole).joined(separator: ", ")), weekly))
        facts.append(.make(averages(input.volume).map { String(format: C.volumeAveragesFormat, whole($0.first), $0.weeks, whole($0.last), $0.weeks) }, weekly))
        if input.strengthWeeks.count > 1 {
            facts.append(.make(String(format: C.strengthFormat, input.strengthWeeks.dropLast().map { String($0.count) }.joined(separator: ", ")), weekly))
            facts.append(.make(String(format: C.strengthAverageFormat, EvolutionSummaryText.sessions(EvolutionStrengthWeek.average(input.strengthWeeks))), weekly))
        }
        facts.append(input.zoneShift.flatMap { zones($0, input, history: history) })
        return facts.compactMap { $0 }
    }

    private static func zones(_ shift: ZoneShift, _ input: EvolutionPageInput, history: SharedHistory) -> SharedFact? {
        let now = SharedFact.make(String(format: C.zonesFormat, percent(shift.easyNow)), .runs(since: input.windowStart))
        guard let before = shift.easyBefore, let start = input.windowStart else { return now }
        let previous = CalculationHistory.previousZonesStart(windowStart: start, today: input.today)
        guard history.sharesRuns(since: previous) else { return now }
        return .make(String(format: C.zonesChangeFormat, percent(before), percent(shift.easyNow)), .runs(since: previous))
    }

    private static func value(_ value: Double?, _ kind: IndicatorKind) -> String {
        EvolutionText.value(value, EvolutionConstants.indicatorFormats[kind]) + (C.paceUnitKinds.contains(kind) ? WorkoutConstants.paceUnit : "")
    }

    private static func whole(_ value: Double) -> String { TodayText.decimal(value.rounded(), fractionDigits: 0) }
    private static func percent(_ value: Double) -> Int { Int(value.rounded()) }
}
