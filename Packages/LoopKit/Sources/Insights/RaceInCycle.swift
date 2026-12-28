import Foundation
import LoopCore

private typealias C = RaceInCycleConstants

public func raceCyclePlacement(_ plan: TrainerPlan, raceDay: Day, today: Day, startingOn start: WeekStart = .current) -> RaceCyclePlacement? {
    guard let cycle = plan.cycle, let last = plan.lastDay else { return nil }
    if let next = plan.next, next.start <= raceDay { return nil }
    let displayed = raceDay.weekStart(startingOn: start)
    if let week = plan.week(displayedFrom: displayed) {
        return week.number.map { .week($0, cycle: plan.cycleNumber) }
    }
    let raceWeek = displayed.mainISOWeekStart
    guard raceWeek > last else { return nil }
    guard cycle.continuous else { return .afterPlan }
    return TrainerEngine.cycleOutlook(plan, today: today)
        .first { $0.state == .forecast && $0.first <= raceWeek && raceWeek <= $0.last }
        .map { .week($0.first.days(until: raceWeek) / C.daysPerWeek + 1, cycle: $0.number) }
}

public func raceCycleNotice(
    _ plan: TrainerPlan, raceId: UUID, raceDay: Day, meters: Double, today: Day, startingOn start: WeekStart = .current
) -> RaceCycleNotice? {
    guard plan.cycle != nil, plan.next?.target.raceId != raceId, today < raceDay else { return nil }
    let weeks = today.calendarWeeks(until: raceDay, startingOn: start)
    let isEveInPreviousWeek = weeks > 1 && today.days(until: raceDay) == 1
    guard weeks <= C.noticeWeeks, !isEveInPreviousWeek else { return nil }
    let target = TrainerTarget(kind: .race, name: "", raceId: raceId, date: raceDay, distanceMeters: meters)
    return RaceCycleNotice(
        taperWeeks: TrainerEngine.taperWeeks(for: target, structure: plan.structure), action: weeks == 1 ? .adjustWeek : .createPlan
    )
}
