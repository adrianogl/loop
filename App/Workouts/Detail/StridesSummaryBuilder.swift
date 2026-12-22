import FITReader
import Foundation
import WorkoutAnalysis

enum StridesSummaryBuilder {
    private typealias C = StridesSummaryConstants

    static func isStride(_ block: WorkoutBlock) -> Bool {
        block.strides && block.kind == .active
    }

    static func status(_ block: WorkoutBlock) -> BlockStatus {
        guard isStride(block) else { return block.status }
        guard block.status != .notExecuted else { return .notExecuted }
        return status(speed: block.avgSpeed, target: block.prescribed?.target)
    }

    static func summary(_ positions: [Int], blocks: [WorkoutBlock], bars: [BlockBar]) -> StridesSummary? {
        let valid = positions.filter { blocks.indices.contains($0) }
        let strides = valid.filter { isStride(blocks[$0]) }
        guard let first = strides.first else { return nil }
        let executed = strides.map { blocks[$0] }.filter { $0.status != .notExecuted && $0.seconds > 0 }
        let distance = executed.reduce(0) { $0 + $1.distance }
        let seconds = executed.reduce(0) { $0 + $1.seconds }
        let speed = seconds > 0 ? distance / seconds : nil
        let target = blocks[first].prescribed?.target
        let sizes = Set(strides.compactMap { blocks[$0].prescribed.flatMap { BlockNaming.durationText($0.duration) } })
        let title = sizes.count == 1 && sizes.first != nil
            ? String(format: C.titleFormat, strides.count, sizes.first ?? "")
            : String(format: C.countFormat, strides.count)
        let paces = strides.enumerated().map { index, position in
            StridePace(
                ordinal: String(format: C.ordinalFormat, index + 1),
                pace: blocks[position].status == .notExecuted ? WorkoutDetailConstants.missingValue
                    : WorkoutListModel.paceClock(metersPerSecond: blocks[position].avgSpeed) ?? WorkoutDetailConstants.missingValue
            )
        }
        let recovery = valid.map { blocks[$0] }.first { $0.kind == .recovery }
        return StridesSummary(
            title: title,
            target: targetText(target),
            paceText: WorkoutListModel.paceClock(metersPerSecond: speed),
            status: executed.isEmpty ? .notExecuted : status(speed: speed, target: target),
            paces: paces,
            note: recoveryText(recovery) + C.rule,
            bar: bar(strides, bars: bars, speed: speed)
        )
    }

    private static func status(speed: Double?, target: StepTarget?) -> BlockStatus {
        guard case let .speed(low, _)? = target, low > 0 else { return .noTarget }
        guard let speed, speed > 0 else { return .slower }
        return displayedPace(speed) > displayedPace(low) ? .slower : .inTarget
    }

    private static func displayedPace(_ speed: Double) -> Double {
        (WorkoutConstants.metersPerKilometer / speed).rounded()
    }

    private static func targetText(_ target: StepTarget?) -> String? {
        guard case let .speed(low, high)? = target,
              let fast = WorkoutListModel.paceClock(metersPerSecond: high),
              let slow = WorkoutListModel.paceClock(metersPerSecond: low) else { return nil }
        return String(format: C.targetFormat, fast, slow)
    }

    private static func recoveryText(_ recovery: WorkoutBlock?) -> String {
        guard let step = recovery?.prescribed, let size = BlockNaming.durationText(step.duration) else { return "" }
        return String(format: C.recoveryFormat, size, step.intensity == .rest ? C.walking : C.jogging)
    }

    private static func bar(_ strides: [Int], bars: [BlockBar], speed: Double?) -> BlockBar? {
        let chosen = strides.compactMap { bars.indices.contains($0) ? bars[$0] : nil }
        guard let first = chosen.first else { return nil }
        let actuals = chosen.compactMap(\.actual)
        let actual = actuals.isEmpty ? nil : (actuals.map(\.lowerBound).min() ?? 0)...(actuals.map(\.upperBound).max() ?? 0)
        return BlockBar(metric: first.metric, band: first.band, actual: actual, valueText: WorkoutListModel.paceClock(metersPerSecond: speed))
    }
}
