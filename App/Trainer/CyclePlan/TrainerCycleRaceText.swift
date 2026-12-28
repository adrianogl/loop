import Foundation
import Insights
import LoopCore
import Storage

enum TrainerCycleRaceText {
    private typealias C = TrainerCycleRaceConstants

    static func title(_ race: TrainerRaceOption, today: Day) -> String {
        String(format: C.raceFormat, RacesText.distanceText(race.distance), RacesText.dayText(race.day, today: today))
    }

    static func placement(_ placement: RaceCyclePlacement?, continuous: Bool) -> String? {
        switch placement {
        case .week(let week, let cycle):
            continuous || cycle > 1 ? String(format: C.cycleWeekFormat, week, cycle) : String(format: C.singleCycleWeekFormat, week)
        case .afterPlan: C.afterPlan
        case nil: nil
        }
    }

    static func warning(_ notice: RaceCycleNotice) -> String {
        switch notice.action {
        case .adjustWeek: C.raceWeek
        case .createPlan: notice.taperWeeks > 1 ? C.taperTwoWeeks : C.taperRaceWeek
        }
    }

    static func action(_ action: RaceCycleAction) -> String {
        switch action {
        case .createPlan: C.createPlan
        case .adjustWeek: TrainerAdjustText.weekButton
        }
    }

    static func raceDay(target: TrainerTarget, races: [RaceRecord], today: Day) -> Day? {
        if target.kind == .race { return target.date.flatMap { $0 >= today ? $0 : nil } }
        return targetRace(among: races, today: today).flatMap { Day(iso: $0.day) }
    }

    static func race(among races: [RaceRecord], today: Day) -> TrainerRaceOption? {
        guard let race = targetRace(among: races, today: today), let day = Day(iso: race.day) else { return nil }
        return TrainerRaceOption(id: race.id, name: race.name, day: day, distance: race.distance, goalSeconds: race.goalSeconds)
    }
}
