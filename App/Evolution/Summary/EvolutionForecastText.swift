import Foundation
import LoopCore

enum EvolutionForecastText {
    private typealias C = EvolutionForecastConstants
    private typealias G = GarminComparisonConstants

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

    static func day(_ date: Date) -> String {
        EvolutionSummaryText.formatted(Day.today(now: date), C.dayFormat).replacingOccurrences(of: ".", with: "")
    }

    static func balloon(_ selection: ForecastSelection) -> [ForecastBalloonColumn] {
        let clock = WorkoutListModel.clockText
        let lastYear = [selection.loopLastYear, selection.garminLastYear].compactMap { $0.map(clock) }
        return [
            ForecastBalloonColumn(title: day(selection.date), value: selection.loop.map(clock) ?? EvolutionConstants.emptyValue, isMain: true),
            selection.garmin.map { garmin in
                ForecastBalloonColumn(title: selection.loop.map { GarminComparisonText.selectionGap(garmin - $0) } ?? G.name, value: clock(garmin))
            },
            lastYear.isEmpty ? nil : ForecastBalloonColumn(title: G.lastYearSelectionTitle, value: lastYear.joined(separator: G.separator)),
        ].compactMap { $0 }
    }

    static func spoken(_ selection: ForecastSelection) -> String {
        let columns = balloon(selection)
        let main = selection.loop.map { String(format: C.pointValueFormat, day(selection.date), WorkoutListModel.clockText($0)) } ?? day(selection.date)
        return ([main] + columns.dropFirst().map { "\($0.title) \($0.value)" }).joined(separator: EvolutionBlockConstants.spokenSeparator)
    }
}
