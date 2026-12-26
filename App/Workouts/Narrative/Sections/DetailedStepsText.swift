import Foundation
import Insights
import WorkoutAnalysis

enum DetailedStepsText {
    private typealias C = DetailedStepsConstants

    static func steps(_ source: DetailedNarrativeSource) -> [NarrativePart] {
        let recommendations = source.analysis.recommendations
        let hasStart = recommendations.contains { $0.kind == .startPace }
        return [hasStart ? nil : pacing(source), pause(source)].compactMap { $0 } + recommendations.map { NarrativePart(title: $0.title, text: $0.reason) }
    }

    private static func pacing(_ source: DetailedNarrativeSource) -> NarrativePart? {
        guard let main = source.blocks.mainSeries else {
            guard let halves = DetailedNarrativeRunning.halves(source.analysis) else { return nil }
            let advice = DetailedNarrativeRunning.advice(source.analysis)
            if advice == .keepPacing, source.analysis.kind == .race { return NarrativePart(title: C.keepTitle, text: C.keepRace) }
            return advice.flatMap { part($0, start: clock(halves.first), end: clock(halves.second)) }
        }
        if main.reps.count == 1 {
            return DetailedNarrativeLaps(main.reps[0]).flatMap { laps in laps.advice.flatMap { part($0, start: laps.ends.first, end: laps.ends.last) } }
        }
        let paces = main.reps.filter(\.isFinished).compactMap(\.pace)
        guard let first = paces.first, let last = paces.last, let advice = DetailedNarrativeSeries.advice(main) else { return nil }
        if advice == .keepPacing, source.analysis.finding(.completion) != nil { return nil }
        guard advice == .holdFirst else { return part(advice, start: WorkoutFormat.clock(first), end: WorkoutFormat.clock(last)) }
        guard let target = DetailedBlockText.target(main)?.components(separatedBy: DetailedBlockConstants.rangeSeparator).first else { return nil }
        return NarrativePart(title: String(format: C.holdTitleFormat, main.noun), text: String(format: C.holdFormat, WorkoutFormat.clock(first), target))
    }

    private static func part(_ advice: DetailedAdvice, start: String, end: String) -> NarrativePart? {
        switch advice {
        case .holdFirst: nil
        case .startEasier: NarrativePart(title: C.easierTitle, text: String(format: C.easierFormat, start, end))
        case .keepPacing: NarrativePart(title: C.keepTitle, text: C.keep)
        }
    }

    private static func pause(_ source: DetailedNarrativeSource) -> NarrativePart? {
        guard let main = source.blocks.mainSeries,
              let rest = DetailedBlockParts.rests(main, blocks: source.workoutBlocks).filter(\.isOffPlan).max(by: { abs($0.seconds - ($0.planned ?? 0)) < abs($1.seconds - ($1.planned ?? 0)) }),
              let planned = rest.planned else { return nil }
        let isLonger = rest.seconds > planned
        return NarrativePart(
            title: String(format: C.pauseTitleFormat, WorkoutFormat.clock(planned)),
            text: String(format: isLonger ? C.pauseLongerFormat : C.pauseShorterFormat, rest.after, main.noun, WorkoutFormat.clock(rest.seconds))
        )
    }

    private static func clock(_ seconds: Int) -> String { WorkoutFormat.clock(Double(seconds)) }
}
