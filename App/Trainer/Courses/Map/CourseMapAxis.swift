import Foundation

enum CourseMapAxis {
    private typealias C = CourseMapPageConstants

    static func ticks(_ range: ClosedRange<Double>) -> [Double] {
        let length = range.upperBound - range.lowerBound
        let steps = C.tickStepsKilometers.map { $0 * 1_000 }
        guard let step = steps.first(where: { length / $0 <= C.maximumTicks }) ?? steps.last else { return [] }
        let first = (range.lowerBound / step).rounded(.up) * step
        let inner = stride(from: first, through: range.upperBound - length * C.lastTickShare, by: step)
        return Array(inner) + [range.upperBound]
    }

    static func adjusted(_ meters: Double, forward: Bool, in range: ClosedRange<Double>) -> Double {
        let length = range.upperBound - range.lowerBound
        let step = C.adjustStepsMeters.first { length / $0 <= C.adjustCount } ?? C.adjustStepsMeters.last ?? length
        let next = forward ? ((meters / step).rounded(.down) + 1) * step : ((meters / step).rounded(.up) - 1) * step
        return CourseMapPlan.clamped(next, to: range)
    }
}
