import Foundation
import Insights
import WorkoutAnalysis

enum DetailedEvolutionText {
    private typealias C = DetailedEvolutionConstants

    static func paragraphs(_ source: DetailedNarrativeSource) -> [String] {
        guard let main = source.blocks.mainSeries else { return running(source) }
        let shape = main.reps.count > 1 ? DetailedPaceReading(main.reps.filter(\.isFinished))?.shape : DetailedNarrativeLaps(main.reps[0])?.shape
        let meaning = shape.flatMap { meaning($0, main: main, analysis: source.analysis) }
        return [[DetailedNarrativeFallback.text(main)], [ends(main, shape: shape), meaning, others(source.blocks, main: main)].compactMap { $0 }].joinedSentences
    }

    private static func meaning(_ shape: DetailedPaceShape, main: DetailedBlock, analysis: DetailedAnalysis) -> String? {
        guard !main.abandonsLast else { return nil }
        let isInterrupted = analysis.finding(.completion) != nil
        switch shape {
        case .steady:
            guard !isInterrupted, main.target == nil || main.reps.allSatisfy(\.isOnTarget) else { return nil }
            return main.reps.count == 1 ? C.steadySingle : C.meanings[.steady]
        case .built:
            return isInterrupted || DetailedNarrativeLaps(main.reps[0])?.descentHelps == true && main.reps.count == 1 ? nil : C.meanings[.built]
        default: return C.meanings[shape]
        }
    }

    private static func runningMeaning(_ analysis: DetailedAnalysis) -> String? {
        guard let shape = DetailedNarrativeRunning.shape(analysis) else { return nil }
        if [.steady, .built].contains(shape), analysis.finding(.completion) != nil { return nil }
        if shape == .steady, (analysis.kpis.driftPercent ?? 0) >= DetailedNarrativeFallbackConstants.highDriftPercent { return nil }
        return C.runningMeanings[shape]
    }

    private static func running(_ source: DetailedNarrativeSource) -> [String] {
        let analysis = source.analysis
        let notes = [NarrativeNote.completion(analysis), NarrativeNote.pauses(analysis), NarrativeNote.repeats(analysis)].compactMap { $0?.text }
        let evolution = [NarrativeNote.fade(analysis)?.text].compactMap { $0 } + DetailedNarrativeRunning.evolution(analysis) + [runningMeaning(analysis)].compactMap { $0 }
        return [evolution, notes].joinedSentences
    }

    private static func ends(_ block: DetailedBlock, shape: DetailedPaceShape?) -> String? {
        let thirds = DetailedSeriesMath.thirds(block)
        guard shape != .steady, thirds.count == NarrativeDraftConstants.thirds, !block.abandonsLast else { return nil }
        let start = WorkoutFormat.clock(thirds[0].pace)
        let end = WorkoutFormat.clock(thirds[2].pace)
        return start == end
            ? String(format: C.sameEndsFormat, thirds[2].count, block.pluralNoun, thirds[0].count, start)
            : String(format: C.endsFormat, thirds[0].count, block.pluralNoun, start, thirds[2].count, end)
    }

    private static func others(_ blocks: [DetailedBlock], main: DetailedBlock) -> String? {
        let items = blocks.filter { $0.role == .series && $0.id != main.id }.compactMap { block in
            block.pace.map { String(format: C.otherFormat, block.title, WorkoutFormat.clock($0)) + place(block) }
        }
        return items.isEmpty ? nil : String(format: C.othersFormat, items.formatted(.list(type: .and).locale(WorkoutFormat.locale)))
    }

    private static func place(_ block: DetailedBlock) -> String {
        guard block.target != nil else { return "" }
        let hits = block.reps.filter(\.isOnTarget).count
        if hits == block.reps.count { return hits == 1 ? C.otherOnTarget : C.othersOnTarget }
        return block.reps.count == 1 ? C.otherOffTarget : String(format: C.otherHitsFormat, hits)
    }
}
