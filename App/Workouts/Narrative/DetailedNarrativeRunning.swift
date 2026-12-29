import Foundation
import Insights
import WorkoutAnalysis

enum DetailedNarrativeRunning {
    private typealias C = DetailedNarrativeFallbackConstants

    static func total(_ source: DetailedNarrativeSource) -> String? {
        let current = source.analysis.current
        guard let pace = current.pace else { return nil }
        let kilometers = TodayText.decimal(current.kilometers, fractionDigits: 1)
        let text = source.analysis.strides.map { strides in
            String(
                format: C.runningBeforeFormat, kilometers, WorkoutFormat.clock(pace),
                strides.isHills ? DetailedNarrativeFactsConstants.ofHills : DetailedNarrativeFactsConstants.ofStrides
            )
        } ?? String(format: C.runningFormat, kilometers, WorkoutFormat.clock(pace))
        return text + (current.heartRate.map { String(format: C.easyHeartRateFormat, Int($0.rounded())) } ?? "") + C.period
    }

    static func evolution(_ analysis: DetailedAnalysis) -> [String] {
        let splits = analysis.splits
        guard let halves = halves(analysis) else { return [range(splits)].compactMap { $0 } }
        guard analysis.fadeKm == nil else { return [slowest(splits)].compactMap { $0 } }
        let text = if halves.isSlower {
            halves.climbExplainsAll
                ? String(format: C.halvesClimbFormat, clock(halves.second), clock(halves.first))
                : String(format: C.halvesSlowerFormat, clock(halves.first), clock(halves.second))
        } else if halves.isEqual {
            equalHalves(clock(halves.first), clock(halves.second), splits: splits, isRegular: halves.isRegular)
        } else {
            String(format: C.halvesFasterFormat, clock(halves.first), clock(halves.second))
        }
        return [text, halves.descentHelps ? C.descentHelped : nil, slowest(splits)].compactMap { $0 }
    }

    static func shape(_ analysis: DetailedAnalysis) -> DetailedPaceShape? {
        guard analysis.fadeKm == nil else { return fadesAfterFasterKilometers(analysis) ? .faded : nil }
        guard let halves = halves(analysis) else { return nil }
        if halves.isEqual { return halves.isRegular ? .steady : .uneven }
        if halves.isSlower { return halves.climbExplainsMost ? nil : .faded }
        return halves.descentHelps ? nil : .built
    }

    static func descentHidesFade(_ analysis: DetailedAnalysis) -> Bool {
        guard let parts = fadeParts(analysis) else { return false }
        return mean(parts.after) < mean(parts.before)
    }

    private static func fadesAfterFasterKilometers(_ analysis: DetailedAnalysis) -> Bool {
        guard let parts = fadeParts(analysis) else { return true }
        return (parts.before.dropFirst().max() ?? 0) < Double(mean(parts.after))
    }

    private static func fadeParts(_ analysis: DetailedAnalysis) -> (before: [Double], after: [Double])? {
        guard let kilometer = analysis.fadeKm else { return nil }
        let before = analysis.splits.filter { $0.km < kilometer }.map(\.paceSeconds)
        let after = analysis.splits.filter { $0.km >= kilometer }.map(\.paceSeconds)
        return before.isEmpty || after.isEmpty ? nil : (before, after)
    }

    static func advice(_ analysis: DetailedAnalysis) -> DetailedAdvice? {
        guard let halves = halves(analysis) else { return nil }
        if halves.isSlower { return halves.levelChange >= C.halfStep && !halves.climbExplainsMost ? .startEasier : nil }
        return analysis.fadeKm == nil && analysis.finding(.completion) == nil && halves.isEqual && halves.isRegular && (analysis.kpis.driftPercent ?? 0) < C.highDriftPercent ? .keepPacing : nil
    }

    static func halves(_ analysis: DetailedAnalysis) -> DetailedHalves? {
        let splits = analysis.splits
        guard splits.count >= C.minimumSplits, analysis.kind != .intervals else { return nil }
        let half = splits.count / 2
        let first = mean(splits.prefix(half).map(\.paceSeconds))
        let second = mean(splits.dropFirst(half).map(\.paceSeconds))
        let levelChange = mean(splits.dropFirst(half).map(\.levelPace)) - mean(splits.prefix(half).map(\.levelPace))
        return DetailedHalves(first: first, second: second, levelChange: levelChange, spread: spread(splits.map(\.levelPace)))
    }

    private static func equalHalves(_ first: String, _ second: String, splits: [DetailedSplit], isRegular: Bool) -> String {
        if isRegular { return String(format: C.halvesSteadyFormat, first, second) }
        let paces = splits.map(\.paceSeconds)
        guard spread(paces) >= C.maximumKilometerRange, let fast = paces.min(), let slow = paces.max() else { return String(format: C.halvesEqualFormat, first, second) }
        return String(format: C.halvesVariedFormat, first, second, WorkoutFormat.clock(fast), WorkoutFormat.clock(slow))
    }

    private static func spread(_ paces: [Double]) -> Double {
        let settled = paces.dropFirst()
        return (settled.max() ?? 0) - (settled.min() ?? 0)
    }

    private static func slowest(_ splits: [DetailedSplit]) -> String? {
        guard let slow = splits.dropFirst().max(by: { $0.paceSeconds < $1.paceSeconds }) else { return nil }
        let isSlowest = splits.allSatisfy { $0.paceSeconds <= slow.paceSeconds }
        let average = splits.reduce(0) { $0 + $1.paceSeconds } / Double(splits.count)
        guard isSlowest, slow.paceSeconds - average >= C.minimumSlowKilometer else { return nil }
        let pace = WorkoutFormat.clock(slow.paceSeconds)
        return slow.climb >= C.minimumClimb && slow.climb > slow.descent
            ? String(format: C.slowestClimbFormat, slow.km, Int(slow.climb.rounded()), pace)
            : String(format: C.slowestFormat, slow.km, pace)
    }

    private static func range(_ splits: [DetailedSplit]) -> String? {
        guard splits.count > 1, let fast = splits.map(\.paceSeconds).min(), let slow = splits.map(\.paceSeconds).max(), WorkoutFormat.clock(fast) != WorkoutFormat.clock(slow) else { return nil }
        return String(format: C.rangeFormat, WorkoutFormat.clock(fast), WorkoutFormat.clock(slow))
    }

    private static func mean(_ values: [Double]) -> Int { Int((values.reduce(0, +) / Double(values.count)).rounded()) }
    private static func clock(_ seconds: Int) -> String { WorkoutFormat.clock(Double(seconds)) }
}
