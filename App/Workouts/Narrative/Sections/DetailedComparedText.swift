import Foundation
import Insights
import WorkoutAnalysis

enum DetailedComparedText {
    private typealias C = DetailedComparedConstants

    static func paragraphs(_ source: DetailedNarrativeSource) -> [String] {
        guard !source.compared.isEmpty else { return [] }
        let others = source.compared.filter(\.isOtherFormat)
        let latest = source.compared.first { !$0.isOtherFormat }
        let notes = NarrativeNote.paceHistory(source.analysis).map(\.text)
        return [latest.map { comparison($0, source: source) } ?? [], notes, reference(others, hasSimilar: latest != nil, source: source)].joinedSentences
    }

    static func date(_ run: DetailedComparedRun) -> String { String(format: C.dateFormat, run.day.day, TodayConstants.months[run.day.month - 1]) }

    private static func comparison(_ run: DetailedComparedRun, source: DetailedNarrativeSource) -> [String] {
        let current = source.analysis.current
        guard let now = current.pace else { return [] }
        let gap = Int(now.rounded()) - Int(run.pace.rounded())
        let pace = gap == 0 ? C.samePace : String(format: gap < 0 ? C.fasterFormat : C.slowerFormat, WorkoutFormat.paceGap(gap))
        let beats = zip(current.heartRate, run.heartRate).map { Int($0.rounded()) - Int($1.rounded()) }
        let heartRate = beats.map { $0 == 0 ? C.sameHeartRate : String(format: $0 < 0 ? C.lowerHeartRateFormat : C.higherHeartRateFormat, abs($0)) }
        let size = size(run, source: source)
        if size == nil, gap == 0, beats == 0 { return [String(format: C.latestFormat, date(run)), C.equal] }
        let items = [size, pace, heartRate].compactMap { $0 }
        let reading = beats.map { DetailedComparedReading(pace: DetailedMetricKind.pace.direction(Double(gap)), heartRate: DetailedMetricKind.heartRate.direction(Double($0))) }
        let volume = reading == DetailedComparedReading(pace: .same, heartRate: .same) ? volume(run, source: source) : nil
        return [
            String(format: C.comparisonFormat, date(run), items.formatted(.list(type: .and).locale(WorkoutFormat.locale))),
            volume ?? reading.flatMap { C.meanings[$0] } ?? "",
        ]
    }

    private static func volume(_ run: DetailedComparedRun, source: DetailedNarrativeSource) -> String? {
        guard size(run, source: source) != nil else { return nil }
        guard let main = source.blocks.mainSeries, let repeats = run.repeats else {
            let gap = source.analysis.current.kilometers - run.kilometers
            return abs(gap) < C.volumeStepKilometers ? nil : gap > 0 ? C.moreVolume : C.lessVolume
        }
        return main.reps.count > repeats ? C.moreVolume : C.lessVolume
    }

    private static func size(_ run: DetailedComparedRun, source: DetailedNarrativeSource) -> String? {
        guard let main = source.blocks.mainSeries else {
            guard run.repeats == nil else { return nil }
            let gap = ((source.analysis.current.kilometers - run.kilometers) * 10).rounded() / 10
            guard gap != 0 else { return nil }
            if source.analysis.current.hasStrides || run.hasStrides {
                let noun = DetailedKindNoun.of(source.analysis.kind)
                return String(
                    format: gap > 0 ? C.morePartFormat : C.fewerPartFormat, noun.form("o", "a"), noun.singular,
                    WorkoutFormat.blockDistance(abs(gap) * WorkoutConstants.metersPerKilometer)
                )
            }
            return String(format: gap > 0 ? C.moreKilometersFormat : C.fewerKilometersFormat, TodayText.decimal(abs(gap), fractionDigits: 1))
        }
        guard let repeats = run.repeats, run.size == main.size, repeats != main.reps.count else { return nil }
        let gap = main.reps.count - repeats
        return String(format: gap > 0 ? C.moreRepeatsFormat : C.fewerRepeatsFormat, abs(gap), abs(gap) == 1 ? main.noun : main.pluralNoun)
    }

    private static func reference(_ others: [DetailedComparedRun], hasSimilar: Bool, source: DetailedNarrativeSource) -> [String] {
        guard !others.isEmpty else { return [] }
        let opening = hasSimilar
            ? others.count == 1 ? String(format: C.otherOneFormat, date(others[0])) : C.otherMany
            : String(format: others.count == 1 ? C.onlyOtherOneFormat : C.onlyOtherManyFormat, source.analysis.windowDays)
        return [opening, source.blocks.mainSeries == nil ? C.otherDistance : C.otherSeries]
    }

    private static func zip(_ first: Double?, _ second: Double?) -> (Double, Double)? {
        first.flatMap { first in second.map { (first, $0) } }
    }
}
