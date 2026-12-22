import Foundation
import Insights
import WorkoutAnalysis
import Narrative

enum EvolutionText {
    typealias C = EvolutionConstants

    static let achievementsTab = GamificationText.achievementsTab

    static func value(_ value: Double?, _ format: MetricValueFormat?) -> String {
        guard let value, let format else { return C.emptyValue }
        switch format {
        case .pace, .duration:
            return WorkoutListModel.clockText(value)
        case .number(let decimals, let unit):
            return TodayText.decimal(value, fractionDigits: decimals) + unit
        }
    }

    static func delta(_ value: Double?, _ format: MetricValueFormat?) -> String? {
        guard let value, let format else { return nil }
        switch format {
        case .pace, .duration:
            let seconds = Int(abs(value).rounded())
            let sign = seconds == 0 ? "" : (value > 0 ? "+" : C.minusSign)
            return sign + WorkoutListModel.clockText(Double(seconds))
        case .number(let decimals, let unit):
            return TodayText.signed(value, fractionDigits: decimals) + unit
        }
    }

    static func changePhrase(_ value: Double?, _ format: MetricValueFormat?, feminine: Bool = false) -> String? {
        guard let value, let format else { return nil }
        switch format {
        case .pace, .duration:
            let seconds = abs(value).rounded()
            guard seconds > 0 else { return C.noChange }
            var unit = ""
            if case .pace = format { unit = C.perKilometerSuffix }
            let amount = (seconds < C.secondsPerMinute ? "\(Int(seconds))\(C.nonBreakingSpace)s" : WorkoutListModel.clockText(seconds)) + unit
            let faster = feminine ? C.fasterFeminine : C.faster
            let slower = feminine ? C.slowerFeminine : C.slower
            return "\(amount) \(value < 0 ? faster : slower)"
        case .number(let decimals, let unit):
            let amount = TodayText.decimal(abs(value), fractionDigits: decimals)
            guard amount != TodayText.decimal(0, fractionDigits: decimals) else { return C.noChange }
            return "\(amount)\(unit) \(value > 0 ? C.more : C.less)"
        }
    }

    static func marginText(_ kind: IndicatorKind) -> String? {
        guard let margin = indicatorMargin(kind) else { return nil }
        if margin.relative { return TodayText.decimal(margin.value * 100, fractionDigits: margin.value < 0.01 ? 1 : 0) + "%" }
        switch C.indicatorFormats[kind] {
        case .pace: return "\(Int(margin.value))\(C.nonBreakingSpace)s\(C.perKilometerSuffix)"
        case .number(let decimals, _): return TodayText.decimal(margin.value, fractionDigits: margin.value.rounded() == margin.value ? 0 : max(decimals, 1))
        default: return nil
        }
    }

    static func goalGapPhrase(_ gap: Double?) -> String? {
        guard let gap else { return nil }
        let seconds = abs(gap).rounded()
        guard seconds > 0 else { return C.onGoal }
        let amount = seconds < C.secondsPerMinute ? "\(Int(seconds))\(C.nonBreakingSpace)s" : WorkoutListModel.clockText(seconds)
        return String(format: gap > 0 ? C.aboveGoalFormat : C.belowGoalFormat, amount)
    }

    static func verdictTitle(_ facts: OverallFacts, period: MetricPeriod) -> String {
        guard facts.total > 0 else { return C.verdictUnknown }
        switch facts.verdict {
        case .better: return String(format: C.verdictBetterFormat, C.verdictReferences[period] ?? "")
        case .stable: return String(format: C.verdictStableFormat, C.verdictStableReferences[period] ?? "")
        case .worse: return String(format: C.verdictWorseFormat, C.verdictReferences[period] ?? "")
        }
    }

    static func dumbbells(overall: OverallState, outlook: RaceOutlook) -> [IndicatorDumbbellData] {
        overall.indicators.map { indicator in
            let format = C.indicatorFormats[indicator.kind]
            let isPrediction = indicator.kind == .racePrediction
            let then = indicator.today.flatMap { today in indicator.delta.map { today - $0 } }
            let goal = isPrediction ? indicator.today.flatMap { today in indicator.goalGap.map { today - $0 } } : nil
            return IndicatorDumbbellData(
                kind: indicator.kind,
                name: name(indicator.kind, outlook: outlook),
                then: then,
                today: indicator.today,
                goal: goal,
                lowerIsBetter: C.lowerIsBetterIndicators.contains(indicator.kind),
                todayText: value(indicator.today, format),
                windowed: C.windowedIndicators.contains(indicator.kind),
                deltaText: indicatorChange(indicator, format: format),
                shortDeltaText: shortDelta(indicator, format: format),
                trend: indicator.trend,
                goalText: isPrediction ? goalGapPhrase(indicator.goalGap) : nil,
                goalPending: (indicator.goalGap ?? 0) > 0
            )
        }
    }

    static func shortDelta(_ indicator: Indicator, format: MetricValueFormat?) -> String? {
        guard let delta = indicator.delta, let format else { return nil }
        switch format {
        case .pace, .duration:
            let seconds = abs(delta).rounded()
            return seconds < C.secondsPerMinute ? "\(Int(seconds))\(C.nonBreakingSpace)s" : WorkoutListModel.clockText(seconds)
        case .number(let decimals, _):
            return TodayText.decimal(abs(delta), fractionDigits: decimals)
        }
    }

    static func worsenedNote(overall: OverallState, outlook: RaceOutlook) -> String? {
        let parts = overall.indicators.filter { $0.trend == .worse }.prefix(C.worsenedLimit).compactMap { worsenedPart($0, outlook: outlook) }
        guard let first = parts.first else { return nil }
        let rest = parts.dropFirst().map { $0.prefix(1).lowercased() + $0.dropFirst() }
        return ([first] + rest).joined(separator: C.worsenedJoiner) + "."
    }

    private static func worsenedPart(_ indicator: Indicator, outlook: RaceOutlook) -> String? {
        guard let delta = indicator.delta, let format = C.indicatorFormats[indicator.kind], var subject = C.indicatorSubjects[indicator.kind] else { return nil }
        if indicator.kind == .racePrediction, !outlook.label.isEmpty { subject = String(format: C.predictionSubjectFormat, outlook.label) }
        switch format {
        case .pace, .duration:
            guard let phrase = changePhrase(delta, format, feminine: indicator.kind == .racePrediction), phrase != C.noChange else { return nil }
            return String(format: C.worsenedChangeFormat, subject, phrase)
        case .number(let decimals, let unit):
            let amount = TodayText.decimal(abs(delta), fractionDigits: decimals) + unit
            return String(format: delta < 0 ? C.worsenedFellFormat : C.worsenedRoseFormat, subject, amount)
        }
    }

    static func indicatorChange(_ indicator: Indicator, format: MetricValueFormat?) -> String? {
        guard let phrase = changePhrase(indicator.delta, format, feminine: indicator.kind == .racePrediction) else { return nil }
        guard indicator.trend == .same, phrase != C.noChange, let margin = marginText(indicator.kind) else { return phrase }
        return String(format: C.withinMarginFormat, phrase, margin)
    }

    static func name(_ kind: IndicatorKind, outlook: RaceOutlook) -> String {
        switch kind {
        case .racePrediction: outlook.label.isEmpty ? C.predictionPrefix : "\(C.predictionPrefix) \(outlook.label)"
        case .vo2max: C.metricNames[.vo2max] ?? ""
        case .fitness: C.metricNames[.fitness] ?? ""
        case .zone2Pace: C.metricNames[.zone2Pace] ?? ""
        case .thresholdPace: C.metricNames[.thresholdPace] ?? ""
        case .monthlyVolume: C.metricNames[.monthlyVolume] ?? ""
        }
    }

    static func recordComparison(predicted: Double, meters: Double, records: [PersonalRecord]) -> PredictionRecordComparison? {
        guard predicted > 0 else { return nil }
        guard let record = EvolutionExtras.record(for: meters, in: records) else {
            return PredictionRecordComparison(text: EvolutionConstants.recordMissing, beats: false)
        }
        let best = WorkoutFormat.clock(record.seconds)
        let gap = (record.seconds - predicted).rounded()
        if gap > 0 { return PredictionRecordComparison(text: String(format: EvolutionConstants.recordBeatFormat, RecordText.gain(gap), best), beats: true) }
        if gap < 0 { return PredictionRecordComparison(text: String(format: EvolutionConstants.recordAboveFormat, RecordText.gain(-gap), best), beats: false) }
        return PredictionRecordComparison(text: String(format: EvolutionConstants.recordEqualFormat, best), beats: false)
    }

    static func change(kind: MetricKind, stats: MetricStats) -> (text: String, trend: IndicatorTrend)? {
        guard let change = stats.change, let text = changePhrase(change, C.metricFormats[kind], feminine: kind.predictionMeters != nil) else { return nil }
        guard text != C.noChange else { return (text, .same) }
        if C.lowerIsBetter.contains(kind) { return (text, change < 0 ? .better : .worse) }
        if C.higherIsBetter.contains(kind) { return (text, change > 0 ? .better : .worse) }
        return (text, .unknown)
    }

    static func statCells(kind: MetricKind, stats: MetricStats) -> [MetricStatCell] {
        let format = C.metricFormats[kind]
        return [
            MetricStatCell(title: C.detailCurrent, value: value(stats.current, format)),
            MetricStatCell(title: C.detailAverage, value: value(stats.average, format)),
            MetricStatCell(title: C.detailMinimum, value: value(stats.minimum, format)),
            MetricStatCell(title: C.detailMaximum, value: value(stats.maximum, format)),
        ]
    }

    static func lastYearLine(kind: MetricKind, stats: MetricStats, lastYear: [ChartPoint]) -> String? {
        guard !lastYear.isEmpty, let average = stats.average else { return nil }
        let previous = lastYear.map(\.value).reduce(0, +) / Double(lastYear.count)
        let format = C.metricFormats[kind]
        guard let diff = changePhrase(previous - average, format, feminine: true) else { return nil }
        guard diff != C.noChange else { return String(format: C.detailLastYearEqualFormat, value(previous, format)) }
        return String(format: C.detailLastYearFormat, value(previous, format), diff)
    }
}
