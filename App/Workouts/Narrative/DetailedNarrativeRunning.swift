import Foundation
import Insights
import WorkoutAnalysis

enum DetailedNarrativeRunning {
    private typealias C = DetailedNarrativeFallbackConstants

    static func sentences(_ analysis: DetailedAnalysis) -> [String] {
        let splits = analysis.splits
        let total = analysis.current.pace.map { String(format: C.runningFormat, TodayText.decimal(analysis.current.kilometers, fractionDigits: 1), WorkoutFormat.clock($0)) }
        guard splits.count >= C.minimumSplits, analysis.kind != .intervals else { return [total, range(splits)].compactMap { $0 } }
        let half = splits.count / 2
        let first = mean(splits.prefix(half).map(\.paceSeconds))
        let second = mean(splits.dropFirst(half).map(\.paceSeconds))
        let change = second - first
        let levelChange = mean(splits.dropFirst(half).map(\.levelPace)) - mean(splits.prefix(half).map(\.levelPace))
        let isSlower = change >= C.halfStep
        let climbExplainsMost = (change - levelChange) * 2 > change
        let isEqual = abs(change) < C.halfStep
        let isRegular = spread(splits.map(\.levelPace)) < C.maximumKilometerRange
        let halves = if isSlower {
            levelChange < C.halfStep && climbExplainsMost
                ? String(format: C.halvesClimbFormat, clock(second), clock(first))
                : String(format: C.halvesSlowerFormat, clock(first), clock(second))
        } else if isEqual {
            equalHalves(clock(first), clock(second), splits: splits, isRegular: isRegular)
        } else {
            String(format: C.halvesFasterFormat, clock(first), clock(second))
        }
        let advice: String? = isSlower && levelChange >= C.halfStep && !climbExplainsMost ? C.startEasier
            : isEqual && isRegular && (analysis.kpis.driftPercent ?? 0) < C.highDriftPercent ? C.keepPacing : nil
        return [halves, total, slowest(splits), analysis.kpis.driftPercent.map(drift), advice].compactMap { $0 }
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

    private static func drift(_ percent: Double) -> String {
        let whole = Int(percent.rounded())
        if whole < 1 { return C.driftNone }
        return String(format: percent < C.highDriftPercent ? C.driftNormalFormat : C.driftHighFormat, whole)
    }

    private static func mean(_ values: [Double]) -> Int { Int((values.reduce(0, +) / Double(values.count)).rounded()) }
    private static func clock(_ seconds: Int) -> String { WorkoutFormat.clock(Double(seconds)) }
}
