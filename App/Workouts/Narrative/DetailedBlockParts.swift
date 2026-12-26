import Foundation
import WorkoutAnalysis

enum DetailedBlockParts {
    private typealias C = NarrativeDraftConstants

    struct Rest: Equatable {
        let after: Int
        let seconds: Double
        let planned: Double?
        let isTrot: Bool

        var isOffPlan: Bool { planned.map { abs(seconds - $0) >= C.restTolerance } ?? false }
    }

    static func parts(_ block: DetailedBlock, blocks: [WorkoutBlock]) -> [NarrativePart] {
        guard block.role == .series else { return easy(block) }
        guard block.reps.count > 1 else { return single(block) }
        let rests = rests(block, blocks: blocks)
        let pause = restText(rests, block: block).map { NarrativePart(title: rests.allSatisfy(\.isTrot) ? C.trots : C.pauses, text: $0) }
        if block.reps.count >= C.longSeriesRepeats { return thirds(block) + [pause].compactMap { $0 } }
        return [pacePart(block), heartRatePart(block), pause].compactMap { $0 }
    }

    static func rests(_ block: DetailedBlock, blocks: [WorkoutBlock]) -> [Rest] {
        block.reps.dropLast().compactMap { rep in
            let next = rep.position + 1
            guard blocks.indices.contains(next), blocks[next].kind == .recovery, blocks[next].seconds > 0 else { return nil }
            var planned: Double?
            if case .time(let seconds)? = blocks[next].prescribed?.duration { planned = seconds }
            return Rest(after: rep.id, seconds: blocks[next].seconds, planned: planned, isTrot: blocks[next].distance / blocks[next].seconds >= C.trotSpeed)
        }
    }

    private static func thirds(_ block: DetailedBlock) -> [NarrativePart] {
        let thirds = DetailedSeriesMath.thirds(block)
        return zip([C.start, C.middle, C.end], thirds).enumerated().map { index, item in
            let (name, third) = item
            let reps = block.reps.filter { third.first ... third.last ~= $0.id }
            let title = String(format: C.rangeTitleFormat, name, third.first, third.last, WorkoutFormat.clock(third.pace))
            let sentences = [spread(reps, block: block), rank(index, thirds: thirds), heartRate(third, previous: index > 0 ? thirds[index - 1] : nil)]
            return NarrativePart(title: title, text: sentences.compactMap { $0 }.joined(separator: " "))
        }
    }

    private static func spread(_ reps: [DetailedRep], block: DetailedBlock) -> String {
        let paces = reps.filter(\.isFinished).compactMap(\.pace)
        let fast = WorkoutFormat.clock(paces.min() ?? 0)
        let slow = WorkoutFormat.clock(paces.max() ?? 0)
        let range = fast == slow ? String(format: C.sameFormat, reps.count, block.pluralNoun, fast) : String(format: C.betweenFormat, reps.count, block.pluralNoun, fast, slow)
        return range + hits(reps, block: block) + C.period
    }

    private static func hits(_ reps: [DetailedRep], block: DetailedBlock) -> String {
        guard block.target != nil else { return "" }
        let done = reps.filter(\.isOnTarget).count
        let tolerance = reps.contains { $0.place == .slightlyFaster } ? DetailedNarrativeFallbackConstants.hitTolerance : ""
        return done == reps.count ? C.allOnTarget + tolerance : done == 0 ? C.noneOnTarget : String(format: C.someOnTargetFormat, done) + tolerance
    }

    private static func rank(_ index: Int, thirds: [DetailedThird]) -> String? {
        let pace = thirds[index].pace
        let gaps = thirds.indices.filter { $0 != index }.map { pace - thirds[$0].pace }
        if gaps.allSatisfy({ $0 >= C.thirdStep }) { return C.slowest }
        return gaps.allSatisfy { $0 <= -C.thirdStep } ? C.fastest : nil
    }

    private static func heartRate(_ third: DetailedThird, previous: DetailedThird?) -> String? {
        guard let rate = third.heartRate else { return nil }
        let text = String(format: C.meanHeartRateFormat, rate)
        guard let before = previous?.heartRate else { return text + C.period }
        return text + (rate == before ? C.sameHeartRate : String(format: rate > before ? C.higherHeartRateFormat : C.lowerHeartRateFormat, abs(rate - before))) + C.period
    }

    private static func pacePart(_ block: DetailedBlock) -> NarrativePart? {
        let paces = block.reps.filter(\.isFinished).compactMap(\.pace)
        guard let pace = block.pace, !paces.isEmpty else { return nil }
        let clocks = paces.map { WorkoutFormat.clock($0) }
        let list = Set(clocks).count == 1
            ? String(format: C.sameFormat, paces.count, paces.count == 1 ? block.noun : block.pluralNoun, clocks[0])
            : String(format: C.oneByOneFormat, clocks.formatted(.list(type: .and).locale(WorkoutFormat.locale)))
        let steps = zip(paces, paces.dropFirst()).map { $1.rounded() - $0.rounded() }
        let direction = steps.count < 2 ? nil : steps.allSatisfy { $0 < 0 } ? C.eachFaster : steps.allSatisfy { $0 > 0 } ? C.eachSlower : nil
        return NarrativePart(title: String(format: C.paceTitleFormat, WorkoutFormat.clock(pace)), text: [list + hits(block.reps, block: block) + C.period, direction].compactMap { $0 }.joined(separator: " "))
    }

    private static func heartRatePart(_ block: DetailedBlock) -> NarrativePart? {
        let rates = block.reps.compactMap(\.heartRate)
        guard let mean = block.heartRate, rates.count == block.reps.count, let first = rates.first, let last = rates.last, let low = rates.min(), let high = rates.max(), low < high else { return nil }
        let text = first == last ? String(format: C.heartRateBetweenFormat, low, high) : String(format: C.heartRateEndsFormat, first, block.noun, last)
        return NarrativePart(title: String(format: C.heartRateTitleFormat, mean), text: text)
    }

    private static func restText(_ rests: [Rest], block: DetailedBlock) -> String? {
        guard let shortest = rests.map(\.seconds).min(), let longest = rests.max(by: { $0.seconds < $1.seconds }) else { return nil }
        let isTrot = rests.allSatisfy(\.isTrot)
        let low = WorkoutFormat.clock(shortest)
        let high = WorkoutFormat.clock(longest.seconds)
        let planned = Set(rests.compactMap(\.planned))
        let off = rests.filter(\.isOffPlan)
        guard planned.count == 1, let expected = planned.first.map({ WorkoutFormat.clock($0) }), rests.allSatisfy({ $0.planned != nil }) else {
            if rests.count == 1 { return String(format: isTrot ? C.trotOneFormat : C.restOneFormat, low) }
            return low == high ? String(format: isTrot ? C.trotSameFormat : C.restSameFormat, rests.count, low) : String(format: C.restRangeFormat, low, high, longest.after, block.noun)
        }
        guard !off.isEmpty else {
            return rests.count == 1 ? String(format: isTrot ? C.trotOnePlannedFormat : C.restOnePlannedFormat, expected) : String(format: isTrot ? C.trotPlannedFormat : C.restPlannedFormat, rests.count, expected)
        }
        guard off.count <= C.maxListedRests else { return String(format: C.restRangeFormat, low, high, longest.after, block.noun) + " " + String(format: C.restExpectedFormat, expected) }
        let kept = rests.count - off.count
        let opening = kept == 0 ? String(format: C.restExpectedFormat, expected) : String(format: kept == 1 ? C.restKeptOneFormat : C.restKeptFormat, kept, expected)
        let items = off.map { String(format: C.restItemFormat, $0.after, block.noun, WorkoutFormat.clock($0.seconds)) }.formatted(.list(type: .and).locale(WorkoutFormat.locale))
        return [opening, items.prefix(1).uppercased() + items.dropFirst() + C.period, off.count == 1 ? next(off[0], block: block) : nil].compactMap { $0 }.joined(separator: " ")
    }

    private static func next(_ rest: Rest, block: DetailedBlock) -> String? {
        guard let before = block.reps.first(where: { $0.id == rest.after })?.pace, let after = block.reps.first(where: { $0.id == rest.after + 1 })?.pace else { return nil }
        return String(format: C.restNextFormat, block.noun, WorkoutFormat.clock(after), WorkoutFormat.clock(before))
    }

    private static func single(_ block: DetailedBlock) -> [NarrativePart] {
        guard let pace = block.pace else { return [] }
        return [NarrativePart(title: String(format: C.paceTitleFormat, WorkoutFormat.clock(pace)), text: DetailedNarrativeFallback.text(block))]
    }

    private static func easy(_ block: DetailedBlock) -> [NarrativePart] {
        let text = DetailedNarrativeFallback.text(block)
        return text.isEmpty ? [] : [NarrativePart(title: "", text: text)]
    }
}
