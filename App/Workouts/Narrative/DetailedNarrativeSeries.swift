import Foundation
import WorkoutAnalysis

enum DetailedNarrativeSeries {
    private typealias C = DetailedNarrativeFallbackConstants

    static func text(_ block: DetailedBlock) -> String {
        let reps = block.reps.filter(\.isFinished)
        let reading = DetailedPaceReading(reps)
        var sentences = reading.map { evolution($0, reps: reps, block: block) } ?? []
        let places = block.target != nil && (reading?.shape != .steady || commonPlace(block) == nil) ? places(block) : nil
        if let places { sentences.append(places) } else if block.abandonsLast { sentences.append(abandoned(block)) }
        if let heartRate = heartRate(reps, abandonsLast: block.abandonsLast) { sentences.append(heartRate) }
        if let reading, let advice = advice(reading, reps: reps, block: block) { sentences.append(advice) }
        if sentences.isEmpty, let pace = block.pace { sentences.append(String(format: C.seriesAverageFormat, WorkoutFormat.clock(pace))) }
        return sentences.joined(separator: " ")
    }

    static func abandoned(_ block: DetailedBlock) -> String {
        let isSingle = block.reps.count == 1
        let size = block.size.map { String(format: C.abandonedSizeFormat, $0) } ?? ""
        return String(format: isSingle ? C.abandonedOneFormat : C.abandonedFormat, block.noun, size)
    }

    private static func evolution(_ reading: DetailedPaceReading, reps: [DetailedRep], block: DetailedBlock) -> [String] {
        func pace(_ index: Int) -> String { WorkoutFormat.clock(reps[index].pace ?? 0) }
        let last = pace(reading.last)
        let slowest = pace(reading.slowest)
        let fastest = pace(reading.fastest)
        let done = block.abandonsLast ? C.finishedOne : ""
        let suffix = block.target == nil ? "" : reps[reading.first].place.flatMap { C.placeSuffixes[$0] } ?? ""
        let start = reps[reading.first].id
        let opened = start == 1 ? String(format: C.openedFormat, pace(reading.first), suffix) : String(format: C.openedLaterFormat, start, pace(reading.first), suffix)
        let noun = reps.count == block.reps.count ? block.pluralNoun : String(format: C.finishedManyFormat, block.pluralNoun)
        switch reading.shape {
        case .steady:
            let common = block.target == nil ? nil : commonPlace(block).map { String(format: C.seriesSteadyPlaceFormat, label($0, count: reps.count)) }
            if fastest == slowest { return [String(format: C.seriesSameFormat, reps.count, noun, fastest, common ?? "")] }
            return [String(format: C.seriesSteadyFormat, reps.count, noun, fastest, slowest, common ?? "")]
        case .recovered:
            return [opened, String(format: C.seriesRecoveredFormat, reps[reading.slowest].id, slowest, done, last)]
        case .partlyRecovered:
            return [opened, String(format: C.seriesPartlyRecoveredFormat, reps[reading.slowest].id, slowest, done, last)]
        case .settled:
            return [opened, String(format: C.seriesSettledFormat, done, last)]
        case .faded:
            return [opened, slowest == last ? String(format: C.seriesFadedFormat, done, last) : String(format: C.seriesFadedEarlierFormat, reps[reading.slowest].id, slowest, done, last)]
        case .built:
            return [opened, fastest == last ? String(format: C.seriesBuiltFormat, done, last) : String(format: C.seriesBuiltEarlierFormat, reps[reading.fastest].id, fastest, done, last)]
        case .uneven:
            return [opened, String(format: C.seriesUnevenFormat, reps[reading.fastest].id, fastest, reps[reading.slowest].id, slowest)]
        }
    }

    private static func places(_ block: DetailedBlock) -> String? {
        guard block.reps.allSatisfy({ $0.place != nil }) else { return nil }
        let groups = DetailedTargetPlace.allCases.map { place in (place: place, count: block.reps.filter { $0.place == place }.count) }.filter { $0.count > 0 }
        guard let first = groups.first else { return nil }
        if groups.count == 1 { return String(format: C.placeAllFormat, first.count, block.pluralNoun, label(first.place, count: first.count)) }
        let items = [String(format: C.placeFirstFormat, first.count, first.count == 1 ? C.stayedOne : C.stayedMany, label(first.place, count: first.count))]
            + groups.dropFirst().map { String(format: C.placeFirstFormat, $0.count, $0.count == 1 ? C.leftOne : C.leftMany, short($0.place, count: $0.count)) }
        return String(format: C.placeMixedFormat, block.reps.count, block.pluralNoun, items.dropLast().joined(separator: C.itemSeparator) + C.andSeparator + items[items.count - 1])
    }

    private static func commonPlace(_ block: DetailedBlock) -> DetailedTargetPlace? {
        guard let first = block.reps.first?.place, block.reps.allSatisfy({ $0.place == first && $0.pace != nil }) else { return nil }
        return first
    }

    private static func label(_ place: DetailedTargetPlace, count: Int) -> String {
        (count > 1 ? C.placesMany[place] : nil) ?? C.placesOne[place] ?? ""
    }

    private static func short(_ place: DetailedTargetPlace, count: Int) -> String {
        (count > 1 ? C.shortPlacesMany[place] : nil) ?? C.shortPlacesOne[place] ?? label(place, count: count)
    }

    private static func heartRate(_ reps: [DetailedRep], abandonsLast: Bool) -> String? {
        guard reps.count > 1, let first = reps.first, first.id == 1, let last = reps.last, let firstRate = first.heartRate, let lastRate = last.heartRate,
              let firstPace = first.pace, let lastPace = last.pace else { return nil }
        let change = Int(lastPace.rounded()) - Int(firstPace.rounded())
        let pace = abs(change) < C.samePaceStep ? C.similarPace : change > 0 ? C.slowerPace : C.fasterPace
        if lastRate - firstRate >= C.heartRateStep, change > -C.samePaceStep { return String(format: C.heartRateHigherFormat, firstRate, lastRate, abandonsLast ? C.finishedOne : "", pace) }
        if !abandonsLast, firstRate - lastRate >= C.heartRateStep, change < C.samePaceStep { return String(format: C.heartRateLowerFormat, lastRate, firstRate, pace) }
        return nil
    }

    private static func advice(_ reading: DetailedPaceReading, reps: [DetailedRep], block: DetailedBlock) -> String? {
        guard reps.count >= C.minimumAdviceRepeats, reps[reading.first].id == 1 else { return nil }
        let openedFast = block.target != nil && reps[reading.first].opensAboveTarget
        switch reading.shape {
        case .recovered, .settled: return openedFast ? C.holdFirst : nil
        case .faded, .partlyRecovered: return openedFast ? C.holdFirst : C.startEasier
        case .steady: return reps.count == block.reps.count && (block.target == nil || reps.allSatisfy(\.isOnTarget)) ? C.keepPacing : nil
        case .built, .uneven: return nil
        }
    }
}
