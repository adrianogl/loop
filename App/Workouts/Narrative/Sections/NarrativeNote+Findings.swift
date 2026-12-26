import Foundation
import Insights
import WorkoutAnalysis

extension NarrativeNote {
    private typealias C = NarrativeNoteConstants
    private typealias K = DetailedEvidenceKey

    static func completion(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let finding = analysis.finding(.completion), let percent = finding.value(K.percent), let done = finding.value(K.doneKm), let planned = finding.value(K.plannedKm) else { return nil }
        let average = finding.value(K.average).map { String(format: C.completionAverageFormat, whole($0)) }
        return note(.completion, [String(format: C.completionFormat, kilometers(done), kilometers(planned), whole(percent)), average])
    }

    static func fade(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let finding = analysis.finding(.fadeKm), let kilometer = finding.value(K.fadeKm), let slowdown = finding.value(K.slowdown), finding.bars.count == 2 else { return nil }
        let isLeveled = analysis.splits.contains { $0.levelPace != $0.paceSeconds }
        let similar = finding.value(K.similarFadeKm).map { String(format: C.similarFadeFormat, whole($0)) }
        if DetailedNarrativeRunning.descentHidesFade(analysis) {
            return note(.fadeKm, [
                String(format: C.fadeDescentFormat, whole(kilometer) - 1, finding.bars[0].value, finding.bars[1].value),
                String(format: C.slowdownDescentFormat, whole(kilometer), WorkoutFormat.paceGap(whole(slowdown))), similar,
            ])
        }
        return note(.fadeKm, [
            String(format: C.fadeFormat, whole(kilometer), finding.bars[0].value, finding.bars[1].value),
            String(format: isLeveled ? C.slowdownLevelFormat : C.slowdownFormat, whole(kilometer), WorkoutFormat.paceGap(whole(slowdown))),
            similar,
        ])
    }

    static func paceHistory(_ analysis: DetailedAnalysis) -> [NarrativeNote] {
        let faded = (analysis.finding(.startPace)?.value(K.fastFaded) ?? 0) + (analysis.finding(.startPace)?.value(K.slowFaded) ?? 0)
        let notes = faded > 0 ? [startPace(analysis), heldPace(analysis)] : [heldPace(analysis), startPace(analysis)]
        return Array(notes.compactMap { $0 }.prefix(1))
    }

    private static func heldPace(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let finding = analysis.finding(.fadeKm), let fell = finding.value(K.fellRuns), let total = finding.value(K.similarRuns) else { return nil }
        let noun = DetailedKindNoun.of(analysis.kind)
        let held = DetailedNarrativeRunning.halves(analysis)?.isSlower == true ? C.heldOnlyFormat : C.heldOnlyTooFormat
        if total == 1 { return note(.fadeKm, [String(format: fell == 1 ? C.fellOnlyFormat : held, noun.form("No outro", "Na outra"), noun.singular, noun.form("parecido", "parecida"))]) }
        let start = String(format: C.othersFormat, noun.form("Nos outros", "Nas outras"), whole(total), noun.plural, noun.form("parecidos", "parecidas"))
        return note(.fadeKm, [start + (fell == 0 ? noun.form(C.fellNone, C.fellNoneFeminine) : String(format: C.fellFormat, whole(fell), noun.form("deles", "delas")))])
    }

    static func pauses(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let finding = analysis.finding(.pauses), finding.tone != .good else { return nil }
        return note(.pauses, sentences(finding.text))
    }

    static func continuous(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let finding = analysis.finding(.pauses), finding.tone == .good, let longest = finding.value(K.longestKm) else { return nil }
        return note(.pauses, [String(format: C.continuousFormat, kilometers(longest))])
    }

    static func repeats(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard analysis.work == nil, let finding = analysis.finding(.repsConsistency) else { return nil }
        return note(.repsConsistency, sentences(finding.text))
    }

    static func drift(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let drift = analysis.kpis.driftPercent else { return nil }
        let average = analysis.kpis.driftAverage.flatMap { whole($0) >= 1 ? String(format: C.driftAverageFormat, whole($0)) : nil }
        guard whole(drift) >= 1 else { return note(.hrDrift, [C.driftNone, average]) }
        return note(.hrDrift, [String(format: C.driftFormat, whole(drift)), driftReference(whole(drift), kind: analysis.kind), average])
    }

    private static func driftReference(_ percent: Int, kind: RunKind) -> String {
        if kind == .long { return percent > C.driftNormalPercent ? C.driftAboveLong : C.driftNormalLong }
        return percent > C.driftNormalPercent ? C.driftAbove : C.driftNormal
    }

    static func heartRateAtPace(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let finding = analysis.finding(.hrAtPace), let pace = finding.value(K.referencePace), let first = finding.value(K.firstBpm),
              let last = finding.value(K.lastBpm), let days = finding.value(K.spanDays) else { return nil }
        let trend = whole(first) == whole(last)
            ? String(format: C.trendSameFormat, WorkoutFormat.clock(pace), whole(first), whole(days))
            : String(format: C.trendFormat, WorkoutFormat.clock(pace), whole(first), whole(last), whole(days))
        return note(.hrAtPace, [trend, whole(first) == whole(last) ? nil : C.trendMeanings[finding.tone]])
    }

    private static func startPace(_ analysis: DetailedAnalysis) -> NarrativeNote? {
        guard let finding = analysis.finding(.startPace) else { return nil }
        return note(.startPace, sentences(finding.text) + (finding.tone == .fix ? [C.startWeighed] : []))
    }

    static func readiness(_ source: DetailedNarrativeSource) -> NarrativeNote? {
        let finding = source.analysis.finding(.readiness)
        guard let readiness = finding?.value(K.readiness).map(whole) ?? source.readiness else { return nil }
        let groups = finding.flatMap { finding in
            finding.bars.count == 2 ? String(format: C.readinessFormat, finding.bars[0].value, finding.bars[0].label, finding.bars[1].value, finding.bars[1].label) : nil
        }
        return note(.readiness, [String(format: C.readinessDayFormat, readiness), groups] + sentences(finding?.text ?? "").dropFirst().map(Optional.some))
    }

    static func week(_ source: DetailedNarrativeSource) -> NarrativeNote? {
        guard let load = source.weekLoad else { return nil }
        let percent = Int(load.percent.rounded())
        let versus = load.level == .even || percent == 0 ? "" : String(format: percent > 0 ? C.weekAboveFormat : C.weekBelowFormat, abs(percent))
        let kilometers = String(
            format: C.weekFormat, C.weekLevels[load.level] ?? "", kilometers(load.lastKilometers), load.days, kilometers(load.averageKilometers), load.averageWeeks, versus
        )
        return note(.weekLoad, [kilometers, load.hadIntervals ? C.weekIntervals : nil, C.weekMeanings[load.level]])
    }

    static func goal(_ source: DetailedNarrativeSource) -> NarrativeNote? {
        guard source.goals.isEmpty || source.analysis.kind == .long, let finding = source.analysis.finding(.goal) else { return nil }
        return NarrativeNote(title: finding.title, sentences: sentences(finding.text), topics: C.findingTopics[.goal] ?? [])
    }

    private static func note(_ kind: DetailedFindingKind, _ sentences: [String?]) -> NarrativeNote {
        NarrativeNote(sentences: sentences.compactMap { $0 }, topics: C.findingTopics[kind] ?? [])
    }

    private static func whole(_ value: Double) -> Int { Int(value.rounded()) }
    private static func kilometers(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: 1) }
}
