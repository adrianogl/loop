import Foundation
import Insights
import WorkoutAnalysis

enum DetailedHeartRateText {
    private typealias C = DetailedHeartRateConstants

    static func paragraphs(_ source: DetailedNarrativeSource) -> [String] {
        guard let main = source.blocks.mainSeries else { return running(source) }
        let rates = main.reps.compactMap(\.heartRate)
        guard let mean = main.heartRate, rates.count == main.reps.count else { return [] }
        let opening = main.reps.count > 1 ? series(main) : [single(main, mean: mean, isOnly: source.blocks.filter { $0.role == .series }.count == 1)]
        let pauses = main.reps.filter { source.analysis.recoveryDrops[$0.position] != nil }.count
        let drop = DetailedSeriesMath.recoveryDrop(main, drops: source.analysis.recoveryDrops).map { String(format: pauses == 1 ? C.recoveryOneFormat : C.recoveryFormat, $0) }
        let isShort = main.meters / Double(main.reps.count) < C.shortRepeatMeters
        return [opening, [drop, isShort ? C.shortRepeats : nil].compactMap { $0 }].joinedSentences
    }

    private static func single(_ block: DetailedBlock, mean: Int, isOnly: Bool) -> String {
        guard !isOnly, let size = block.size else { return String(format: C.singleFormat, block.noun, mean) }
        return String(format: C.sizedFormat, block.noun, size, mean)
    }

    private static func series(_ block: DetailedBlock) -> [String] {
        let thirds = DetailedSeriesMath.thirds(block)
        let rates = thirds.compactMap(\.heartRate)
        guard let start = rates.count == NarrativeDraftConstants.thirds ? rates[0] : block.reps.first?.heartRate,
              let end = rates.count == NarrativeDraftConstants.thirds ? rates[2] : block.reps.last?.heartRate else { return [] }
        let opening = rates.count == NarrativeDraftConstants.thirds
            ? Set(rates).count == 1 ? String(format: C.thirdsSameFormat, start) : String(format: C.thirdsFormat, rates[0], rates[1], rates[2])
            : start == end ? String(format: C.endsSameFormat, block.noun, start) : String(format: C.endsFormat, start, block.noun, end)
        guard !block.abandonsLast else { return [opening] }
        return [opening, start == end && Set(rates).count < 2 ? C.sameEffort : meaning(end - start, shape: DetailedPaceReading(block.reps.filter(\.isFinished))?.shape)]
    }

    private static func meaning(_ beats: Int, shape: DetailedPaceShape?) -> String {
        guard abs(beats) >= C.step else { return C.flat }
        let isHigher = beats > 0
        let format = switch shape {
        case .steady: isHigher ? C.higherSame : C.lowerSame
        case .built: isHigher ? C.higherFaster : C.lowerFaster
        case .faded, .settled, .partlyRecovered: isHigher ? C.higherSlower : C.lowerSlower
        case .recovered, .uneven, nil: isHigher ? C.higherFormat : C.lowerFormat
        }
        return String(format: format, abs(beats))
    }

    private static func running(_ source: DetailedNarrativeSource) -> [String] {
        let splits = source.analysis.splits
        let rates = splits.compactMap(\.heartRate)
        guard let mean = source.analysis.current.heartRate, rates.count == splits.count, !rates.isEmpty else { return [] }
        var opening = [String(format: C.meanFormat, Int(mean.rounded()))]
        if splits.count >= C.minimumSplits {
            let part = splits.count / NarrativeDraftConstants.thirds
            func average(_ values: ArraySlice<Double>) -> Int { Int((values.reduce(0, +) / Double(values.count)).rounded()) }
            let (start, end) = (average(rates.prefix(part)), average(rates.suffix(part)))
            opening.append(start == end ? String(format: C.runningSameFormat, part, part, start) : String(format: C.runningEndsFormat, start, part, end, part))
        }
        let notes = [NarrativeNote.drift(source.analysis), NarrativeNote.heartRateAtPace(source.analysis)].compactMap { $0?.text }
        return [opening + notes.prefix(1), Array(notes.dropFirst())].joinedSentences
    }
}
