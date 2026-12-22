import Foundation
import LoopCore
import Storage
import SwiftData

private typealias C = GoalStandingConstants

public func goalStandings(context: ModelContext, today: Day, calendar: Calendar = .current) throws -> [GoalStanding] {
    let target = try targetRace(in: context, today: today)?.id
    let races = try context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))
        .compactMap { race -> (race: RaceRecord, day: Day)? in
            guard let day = Day(iso: race.day), day >= today, (race.goalSeconds ?? 0) > 0, race.distance > 0 else { return nil }
            return (race, day)
        }
        .sorted { ($0.race.id == target ? 0 : 1, $0.day) < ($1.race.id == target ? 0 : 1, $1.day) }
    let efforts = races.isEmpty ? [] : try raceEfforts(context: context, today: today)
    let fromRaces = races.map { race, day in
        let goal = race.goalSeconds ?? 0
        let prediction = raceOutlook(distance: race.distance, goalSeconds: goal, efforts: efforts, today: today).today
        return GoalStanding(
            id: race.id, distanceKm: race.distance / C.metersPerKilometer, targetSeconds: goal,
            race: GoalStandingRace(name: race.name, day: day), progress: .time(today: prediction, target: goal)
        )
    }
    return goalStandings(races: fromRaces, goals: try goalSnapshots(context: context, today: today, calendar: calendar))
}

func goalStandings(races: [GoalStanding], goals: [GoalSnapshot]) -> [GoalStanding] {
    (races + goals.map(goalStanding)).reduce(into: []) { shown, standing in
        if !shown.contains(where: { $0.race != nil && isSameGoal($0, standing) }) { shown.append(standing) }
    }
}

private func goalStanding(_ snapshot: GoalSnapshot) -> GoalStanding {
    let progress: GoalStandingProgress = switch snapshot.progress {
    case .time(let time): time.achievedOn.map(GoalStandingProgress.achieved) ?? .time(today: time.todaySeconds, target: snapshot.targetSeconds ?? 0)
    case .continuousLong(let long): long.achievedOn.map(GoalStandingProgress.achieved) ?? .longRuns(met: long.metCount, total: long.runs.count)
    }
    return GoalStanding(id: snapshot.id, distanceKm: snapshot.distanceKm, targetSeconds: snapshot.targetSeconds, race: nil, progress: progress)
}

private func isSameGoal(_ race: GoalStanding, _ goal: GoalStanding) -> Bool {
    guard let first = race.targetSeconds, let second = goal.targetSeconds, race.distanceKm > 0 else { return false }
    return abs(first - second) < C.sameTargetSeconds && abs(race.distanceKm - goal.distanceKm) / race.distanceKm < C.sameDistance
}
