import Insights
import LoopCore
import Storage
import SwiftData

enum RaceGoalsLoader {
    @MainActor static var last: RaceGoals?

    @MainActor static func load(container: ModelContainer, today: Day) async -> RaceGoals {
        let goals = await Task.detached(priority: .userInitiated) { read(container: container, today: today) }.value
        last = goals
        return goals
    }

    nonisolated static func read(container: ModelContainer, today: Day) -> RaceGoals {
        let context = ModelContext(container)
        let standings = (try? goalStandings(context: context, today: today)) ?? []
        guard let target = try? targetRace(in: context, today: today), let day = Day(iso: target.day) else {
            return RaceGoals(race: nil, others: standings)
        }
        let goal = standings.first { $0.id == target.id }
        let race = TargetRaceSummary(
            id: target.id, name: target.name, day: day, meters: target.distance,
            predictionSeconds: prediction(target, goal: goal, context: context, today: today), goal: goal
        )
        return RaceGoals(race: race, others: standings.filter { $0.id != target.id })
    }

    nonisolated private static func prediction(_ race: RaceRecord, goal: GoalStanding?, context: ModelContext, today: Day) -> Double? {
        if case .time(let seconds, _) = goal?.progress { return seconds }
        guard race.distance > 0, let efforts = try? raceEfforts(context: context, today: today) else { return nil }
        return raceOutlook(distance: race.distance, goalSeconds: nil, efforts: efforts, today: today).today
    }
}
