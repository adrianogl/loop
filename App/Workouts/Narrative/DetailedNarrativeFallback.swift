import Foundation
import Insights
import WorkoutAnalysis

enum DetailedNarrativeFallback {
    private typealias C = DetailedNarrativeFallbackConstants

    static func summary(_ analysis: DetailedAnalysis, blocks: [DetailedBlock]) -> String {
        (DetailedNarrativeWork(blocks).map { work($0, analysis: analysis) } ?? running(analysis)).joined(separator: " ")
    }

    static func text(_ block: DetailedBlock) -> String {
        guard block.role == .series else { return easy(block) }
        return block.reps.count > 1 ? series(block) : single(block)
    }

    private static func work(_ work: DetailedNarrativeWork, analysis: DetailedAnalysis) -> [String] {
        var sentences = [String(
            format: C.workFormat, kilometers(analysis.current.kilometers), kilometers(work.meters / WorkoutConstants.metersPerKilometer), work.noun, WorkoutFormat.clock(work.pace)
        )]
        if work.hasTarget, work.count > 1 { sentences.append(onTarget(work.onTarget, of: work.count, noun: work.noun)) }
        if let heartRate = analysis.current.heartRate { sentences.append(String(format: C.workHeartRateFormat, work.noun, Int(heartRate.rounded()))) }
        return sentences
    }

    private static func running(_ analysis: DetailedAnalysis) -> [String] {
        var sentences: [String] = []
        if let pace = analysis.current.pace { sentences.append(String(format: C.averageFormat, WorkoutFormat.clock(pace), kilometers(analysis.current.kilometers))) }
        if let slowest = analysis.splits.max(by: { $0.paceSeconds < $1.paceSeconds }), let fastest = analysis.splits.map(\.paceSeconds).min(), analysis.splits.count > 1 {
            let slow = WorkoutFormat.clock(slowest.paceSeconds)
            if Int((slowest.paceSeconds - fastest).rounded()) < C.minimumPaceRange {
                sentences.append(String(format: C.steadyFormat, WorkoutFormat.clock(fastest), slow))
            } else if slowest.climb >= C.minimumClimb, slowest.climb > slowest.descent {
                sentences.append(String(format: C.slowestClimbFormat, slowest.km, Int(slowest.climb.rounded()), slow))
            } else {
                sentences.append(String(format: C.slowestFormat, slowest.km, slow))
            }
        }
        let heartRates = analysis.splits.compactMap(\.heartRate)
        if heartRates.count > 1, let first = heartRates.first, let last = heartRates.last {
            sentences.append(String(format: C.heartRateFormat, Int(first.rounded()), Int(last.rounded())))
        }
        return sentences
    }

    private static func easy(_ block: DetailedBlock) -> String {
        guard block.meters > 0, let pace = block.pace else {
            return block.strides.map { String(format: C.onlyStridesFormat, $0) + C.period } ?? ""
        }
        var text = String(format: C.easyFormat, WorkoutFormat.blockDistance(block.meters), WorkoutFormat.clock(pace))
        if let heartRate = block.heartRate { text += String(format: C.easyHeartRateFormat, heartRate) }
        if let strides = block.strides { text += String(format: C.easyStridesFormat, strides) }
        return text + C.period
    }

    private static func single(_ block: DetailedBlock) -> String {
        guard let pace = block.pace else { return "" }
        var text = String(format: C.singleFormat, WorkoutFormat.blockDistance(block.meters), WorkoutFormat.clock(pace))
        if block.target != nil { text += block.reps.allSatisfy(\.isOnTarget) ? C.singleOnTarget : C.singleOffTarget }
        if let heartRate = block.heartRate { text += String(format: C.easyHeartRateFormat, heartRate) }
        return text + C.period
    }

    private static func series(_ block: DetailedBlock) -> String {
        var sentences = [block.pace.map { String(format: C.seriesFormat, WorkoutFormat.clock($0)) }].compactMap { $0 }
        if block.target != nil { sentences.append(onTarget(block.reps.filter(\.isOnTarget).count, of: block.reps.count, noun: block.pluralNoun)) }
        let paced = block.reps.filter { $0.pace != nil }
        if let fast = paced.min(by: { ($0.pace ?? 0) < ($1.pace ?? 0) }), let slow = paced.max(by: { ($0.pace ?? 0) < ($1.pace ?? 0) }),
           let fastPace = fast.pace, let slowPace = slow.pace, WorkoutFormat.clock(fastPace) != WorkoutFormat.clock(slowPace) {
            sentences.append(String(format: C.extremesFormat, fast.id, WorkoutFormat.clock(fastPace), slow.id, WorkoutFormat.clock(slowPace)))
        }
        let heartRates = block.reps.compactMap(\.heartRate)
        if heartRates.count > 1, let first = heartRates.first, let last = heartRates.last {
            sentences.append(first == last ? String(format: C.seriesHeartRateSameFormat, first) : String(format: C.seriesHeartRateFormat, first, last))
        }
        return sentences.joined(separator: " ")
    }

    private static func onTarget(_ done: Int, of total: Int, noun: String) -> String {
        if done == total { return String(format: C.onTargetAllFormat, total, noun) }
        return done == 0 ? String(format: C.onTargetNoneFormat, total, noun) : String(format: C.onTargetFormat, done, total, noun)
    }

    private static func kilometers(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: 1) }
}
