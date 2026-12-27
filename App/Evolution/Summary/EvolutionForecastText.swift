import Foundation
import LoopCore
import Metrics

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

    static func name(_ event: PredictionEvent) -> String {
        guard let kind = event.kind else { return C.expiredEvent }
        guard let format = C.eventNames[kind], let kilometers = event.kilometers else { return C.eventShortNames[kind] ?? "" }
        return String(format: format, distance(kind == .race ? official(kilometers) : kilometers))
    }

    static func day(_ day: Day) -> String {
        EvolutionSummaryText.formatted(day, C.eventDayFormat).replacingOccurrences(of: ".", with: "")
    }

    static func spoken(_ event: PredictionEvent) -> String {
        String(format: C.eventValueFormat, name(event), day(event.day), WorkoutListModel.clockText(event.seconds), change(event.change))
    }

    private static func official(_ kilometers: Double) -> Double {
        [C.halfKilometers, C.marathonKilometers].first { abs(kilometers - $0) / $0 <= C.raceTolerance } ?? max(kilometers.rounded(), 1)
    }

    private static func distance(_ kilometers: Double) -> String {
        let rounded = (kilometers * 10).rounded() / 10
        return TodayText.decimal(rounded, fractionDigits: rounded == rounded.rounded() ? 0 : 1)
    }
}
