import Foundation
import LoopCore

enum EvolutionForecastText {
    private typealias C = EvolutionForecastConstants

    static func duration(_ value: Double) -> String {
        let seconds = Int(abs(value).rounded())
        let minute = Int(EvolutionConstants.secondsPerMinute)
        return seconds < minute ? String(format: C.secondsFormat, seconds) : String(format: C.minutesFormat, seconds / minute, seconds % minute)
    }

    static func change(_ change: Double) -> String {
        String(format: change < 0 ? C.fasterFormat : C.slowerFormat, duration(change))
    }

    static func record(today: Double, record: Double?) -> (text: String, beats: Bool) {
        guard let record else { return (C.recordMissing, false) }
        let gap = (record - today).rounded()
        guard gap != 0 else { return (C.recordEqual, false) }
        return (String(format: gap > 0 ? C.recordBeatFormat : C.recordAboveFormat, duration(gap)), gap > 0)
    }

    static func goal(today: Double, target: Double) -> String {
        String(format: C.goalFormat, WorkoutListModel.clockText(target), EvolutionSummaryText.remaining(today: today, target: target))
    }

    static func day(_ point: ChartPoint) -> String {
        EvolutionSummaryText.formatted(Day.today(now: point.date), C.dayFormat).replacingOccurrences(of: ".", with: "")
    }

    static func spoken(_ point: ChartPoint) -> String {
        String(format: C.pointValueFormat, day(point), WorkoutListModel.clockText(point.value))
    }
}
