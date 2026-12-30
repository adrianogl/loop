import Foundation
import Insights

enum SameEffortText {
    private typealias C = SameEffortViewConstants

    static func headline(_ report: SameEffortReport, period: MetricPeriod) -> SameEffortHeadline? {
        let faster = kinds(report, .faster)
        let slower = kinds(report, .slower)
        let unclear = kinds(report, .unclear)
        let since = EvolutionConstants.verdictReferences[period] ?? ""
        let missing = kinds(report, .insufficient)
        guard let leading = [faster, slower].first(where: { !$0.isEmpty }) else {
            guard !unclear.isEmpty else { return nil }
            return SameEffortHeadline(
                primary: String(format: C.unclearHeadlineFormat, EvolutionConstants.verdictStableReferences[period] ?? ""),
                secondary: String(format: C.unclearSentenceFormat, capitalized(places(unclear)))
            )
        }
        let others = [
            faster.isEmpty || slower.isEmpty ? nil : String(format: C.othersSlowerFormat, capitalized(places(slower))),
            unclear.isEmpty ? nil : String(format: C.othersUnclearFormat, capitalized(places(unclear))),
            missing.isEmpty ? nil : String(format: C.othersMissingFormat, capitalized(places(missing))),
        ].compactMap { $0 }
        return SameEffortHeadline(
            primary: String(format: faster.isEmpty ? C.slowerFormat : C.fasterFormat, places(leading), since),
            secondary: others.isEmpty ? C.sameHeartRate : others.joined(separator: " ")
        )
    }

    static func change(_ progress: SameEffortProgress) -> SameEffortLine? {
        guard progress.verdict != .insufficient, let seconds = difference(progress) else { return nil }
        switch progress.verdict {
        case .faster: return SameEffortLine(text: String(format: C.changeFormat, "\(abs(seconds))", EvolutionConstants.faster), trend: .better)
        case .slower: return SameEffortLine(text: String(format: C.changeFormat, "\(abs(seconds))", EvolutionConstants.slower), trend: .worse)
        case .unclear, .insufficient: return SameEffortLine(text: C.unclear, trend: .same)
        }
    }

    static func summary(_ progress: SameEffortProgress) -> String {
        switch progress.verdict {
        case .faster, .slower:
            return String(format: C.averageFormat, progress.groupSize, C.plurals[progress.kind] ?? "")
        case .unclear:
            let seconds = abs(difference(progress) ?? 0)
            return seconds == 0 ? C.sameValue : String(format: C.noiseFormat, "\(seconds)")
        case .insufficient where progress.missingRuns == 0:
            return C.unmeasured
        case .insufficient:
            return progress.missingRuns == 1
                ? C.missingOne[progress.kind] ?? ""
                : String(format: C.missingFormat, progress.missingRuns, C.plurals[progress.kind] ?? "")
        }
    }

    static func heartRate(_ progress: SameEffortProgress) -> String { String(format: C.heartRateFormat, progress.referenceHeartRate) }

    static func pace(_ value: Double?) -> String { value.map(WorkoutListModel.clockText) ?? EvolutionConstants.emptyValue }

    static func spoken(_ progress: SameEffortProgress) -> String {
        [
            C.names[progress.kind], heartRate(progress), progress.before.map(pace), pace(progress.now),
            change(progress)?.text, summary(progress),
        ].compactMap { $0 }.joined(separator: EvolutionBlockConstants.spokenSeparator)
    }

    static func detailSentence(_ progress: SameEffortProgress) -> SameEffortHeadline {
        let format = progress.kind == .easy ? C.detailHeartRateFormat : C.detailHeartRateMasculineFormat
        return SameEffortHeadline(
            primary: change(progress).map { capitalized($0.text) + "." } ?? summary(progress),
            secondary: String(format: format, progress.referenceHeartRate, min(progress.groupSize, progress.runs.count), C.plurals[progress.kind] ?? "")
        )
    }

    static func decision(_ progress: SameEffortProgress) -> String {
        let groups = String(format: C.decisionGroups[progress.kind] ?? "", progress.groupSize, progress.groupSize)
        let chance: String? = switch progress.verdict {
        case .faster: progress.chance.map { String(format: C.chanceFasterFormat, percent($0)) }
        case .slower: progress.chance.map { String(format: C.chanceSlowerFormat, percent($0)) }
        case .unclear, .insufficient: nil
        }
        return [String(format: C.decisionFormat, groups), chance, C.conditions].compactMap { $0 }.joined(separator: " ")
    }

    static func table(_ progress: SameEffortProgress) -> ScoreTable {
        ScoreTable(
            columns: [C.day, C.pace, C.heartRate, heartRate(progress)],
            rows: progress.recentRuns.enumerated().map { index, run in
                ScoreTableRow(id: index, name: run.day.dayMonth, values: [
                    pace(run.pace), "\(Int(run.heartRate.rounded()))", pace(progress.pace(of: run)),
                ])
            }
        )
    }

    static func fadeValue(_ endurance: LongRunEndurance) -> (value: String, unit: String?) {
        guard let typical = endurance.typical else { return (EvolutionConstants.emptyValue, nil) }
        let rounded = Int(typical.rounded())
        return rounded > 0 ? (String(format: C.percentFormat, rounded), C.fadeUnit) : (C.noFade, C.noFadeUnit)
    }

    static func fadeState(_ endurance: LongRunEndurance) -> SameEffortLine? {
        endurance.holds.map { $0 ? SameEffortLine(text: "\(C.holdsSymbol) \(C.holds)", trend: .better) : SameEffortLine(text: C.fades, trend: .worse) }
    }

    static func fadeSummary(_ endurance: LongRunEndurance) -> String {
        guard endurance.typical == nil else { return String(format: C.fadeSummaryFormat, endurance.groupSize, Int(endurance.limit)) }
        return endurance.missingRuns == 1 ? C.fadeMissingOne : String(format: C.fadeMissingFormat, endurance.missingRuns)
    }

    static func fadeLimit(_ endurance: LongRunEndurance) -> String { String(format: C.fadeLimitFormat, Int(endurance.limit)) }

    static func fadeDecision(_ endurance: LongRunEndurance) -> String {
        [String(format: C.fadeMeaningFormat, endurance.groupSize), C.fadeDecision].joined(separator: " ")
    }

    static func fadeSpoken(_ endurance: LongRunEndurance) -> String {
        let value = fadeValue(endurance)
        return [C.fadeTitle, value.value, value.unit, endurance.holds.map { $0 ? C.holds : C.fades }, fadeSummary(endurance)]
            .compactMap { $0 }.joined(separator: EvolutionBlockConstants.spokenSeparator)
    }

    static func fadeTable(_ endurance: LongRunEndurance) -> ScoreTable {
        ScoreTable(
            columns: [C.day, C.fadeStart, C.fadeEnd, C.loss],
            rows: endurance.recentRuns.enumerated().map { index, run in
                ScoreTableRow(id: index, name: run.day.dayMonth, values: [
                    stretch(run.startPace, run.startHeartRate), stretch(run.endPace, run.endHeartRate), signedPercent(run.percent),
                ])
            },
            note: C.fadeTableNote
        )
    }

    static func capitalized(_ text: String) -> String { text.prefix(1).uppercased() + text.dropFirst() }

    private static func kinds(_ report: SameEffortReport, _ verdict: SameEffortVerdict) -> [SameEffortKind] {
        report.progress.filter { $0.verdict == verdict }.map(\.kind)
    }

    private static func places(_ kinds: [SameEffortKind]) -> String {
        let names = kinds.compactMap { C.places[$0] }
        return names.count == 2 ? String(format: C.bothFormat, names[0], names[1]) : names.first ?? ""
    }

    private static func difference(_ progress: SameEffortProgress) -> Int? {
        guard let before = progress.before, let now = progress.now else { return nil }
        return Int(now.rounded()) - Int(before.rounded())
    }

    private static func percent(_ value: Double) -> Int { min(Int((value * 100).rounded()), 99) }

    private static func stretch(_ value: Double, _ heartRate: Double) -> String {
        String(format: C.paceAndHeartRateFormat, pace(value), Int(heartRate.rounded()))
    }

    private static func signedPercent(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        return (rounded < 0 ? EvolutionConstants.minusSign : "") + TodayText.decimal(abs(rounded), fractionDigits: 1) + "%"
    }
}
