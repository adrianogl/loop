import Foundation
import LoopCore

enum GarminComparisonText {
    typealias C = GarminComparisonConstants

    static func amount(_ difference: Double) -> String {
        RecordText.gain(abs(difference.rounded()))
    }

    static func cardGap(_ difference: Double) -> String {
        let rounded = difference.rounded()
        if rounded == 0 { return C.equalToLoop }
        return String(format: rounded < 0 ? C.fasterThanLoopFormat : C.slowerThanLoopFormat, amount(rounded))
    }

    static func caption(_ difference: Double) -> String {
        let rounded = difference.rounded()
        if rounded == 0 { return C.equal }
        return rounded < 0 ? C.garminFaster : C.garminSlower
    }

    static func selectionGap(_ difference: Double) -> String {
        let rounded = difference.rounded()
        if rounded == 0 { return C.selectionEqual }
        return String(format: rounded < 0 ? C.selectionFasterFormat : C.selectionSlowerFormat, amount(rounded))
    }

    static func range(_ range: ClosedRange<Double>) -> String {
        let low = range.lowerBound.rounded()
        let high = range.upperBound.rounded()
        if low == 0 && high == 0 { return C.rangeEqual }
        if low < 0 && high > 0 { return String(format: C.rangeMixedFormat, amount(high), amount(low)) }
        let faster = high <= 0
        let small = faster ? -high : low
        let large = faster ? -low : high
        if small == large {
            return String(format: faster ? C.rangeSingleFasterFormat : C.rangeSingleSlowerFormat, amount(large))
        }
        return String(format: faster ? C.rangeFasterFormat : C.rangeSlowerFormat, amount(small), amount(large))
    }

    static func today(loop: Double?, garmin: Double?) -> GarminTodayComparison? {
        guard let loop, let garmin else { return nil }
        let difference = garmin - loop
        return GarminTodayComparison(
            loop: WorkoutListModel.clockText(loop),
            garmin: WorkoutListModel.clockText(garmin),
            gap: amount(difference),
            caption: caption(difference)
        )
    }

    static func lastYear(loop: Double?, garmin: Double?) -> GarminLastYearValues? {
        guard loop != nil || garmin != nil else { return nil }
        return GarminLastYearValues(loop: loop.map(WorkoutListModel.clockText), garmin: garmin.map(WorkoutListModel.clockText))
    }

    static func selectionDate(_ date: Date) -> String {
        TodayText.readinessDate(Day.today(now: date))
    }
}
