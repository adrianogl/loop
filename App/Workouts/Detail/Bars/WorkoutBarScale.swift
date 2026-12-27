import WorkoutAnalysis

struct WorkoutBarScale {
    let ticks: [Double]
    let cutTick: Double?
    private let bottom: Double
    private let top: Double

    private typealias C = WorkoutChartConstants

    init(main: [Double], others: [Double], target: WorkoutPaceTarget?) {
        let paces = main.isEmpty ? others : main
        let fast = min(paces.min() ?? 0, target?.fast ?? .infinity)
        let slow = max(paces.max() ?? 1, target?.slow ?? 0)
        let needsCut = Self.needsCut(others: main.isEmpty ? [] : others, fast: fast, slow: slow)
        let padding = max((slow - fast) * (needsCut ? C.cutPaddingRatio : C.paddingRatio), needsCut ? C.cutMinimumPadding : C.minimumPadding)
        top = fast
        bottom = slow + padding
        let limit = bottom - (needsCut ? C.cutLowestTickShare : C.lowestTickShare) * (bottom - fast)
        let compressed = others.filter { Self.share($0, top: fast, bottom: slow + padding) < C.cutThreshold }
        cutTick = needsCut && !compressed.isEmpty
            ? (compressed.reduce(0, +) / Double(compressed.count) / C.cutRounding).rounded() * C.cutRounding : nil
        ticks = Self.ticks(from: fast, to: limit, count: C.largestTickCount)
    }

    func share(_ pace: Double) -> Double {
        let linear = Self.share(pace, top: top, bottom: bottom)
        guard let cutTick, linear < C.cutThreshold else { return min(1, max(C.minimumShare, linear)) }
        return min(C.cutShares.upperBound, max(C.cutShares.lowerBound, C.cutShare - (pace - cutTick) * C.cutSharePerSecond))
    }

    static func weight(_ bar: WorkoutBar) -> Double {
        guard !bar.isPause else { return WorkoutBarConstants.pauseWeight }
        let meters = max(bar.block.distance, WorkoutBarConstants.shortestMeters)
        return min(WorkoutBarConstants.largestWeight, WorkoutBarConstants.shortestWeight * (meters / WorkoutBarConstants.shortestMeters).squareRoot())
    }

    static func pace(_ bar: WorkoutBar) -> Double? {
        guard !bar.isPause, !bar.isMissing, let speed = bar.block.avgSpeed, speed > 0 else { return nil }
        return WorkoutConstants.metersPerKilometer / speed
    }

    private static func needsCut(others: [Double], fast: Double, slow: Double) -> Bool {
        let bottom = slow + max((slow - fast) * C.cutPaddingRatio, C.cutMinimumPadding)
        return others.contains { share($0, top: fast, bottom: bottom) < C.cutThreshold }
    }

    private static func share(_ pace: Double, top: Double, bottom: Double) -> Double {
        bottom > top ? (bottom - pace) / (bottom - top) : 1
    }

    static func ticks(from fast: Double, to slow: Double, count: Int) -> [Double] {
        guard slow >= fast else { return [] }
        let step = C.tickSteps.first { (slow / $0).rounded(.down) - (fast / $0).rounded(.up) + 1 <= Double(count) } ?? C.tickSteps[C.tickSteps.count - 1]
        return Array(stride(from: (fast / step).rounded(.up) * step, through: slow, by: step))
    }
}
