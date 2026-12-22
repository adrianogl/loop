import Insights
import LoopCore
import Storage
import SwiftData

enum SidebarGoalsLoader {
    @MainActor static var last: SidebarGoals?

    @MainActor static func load(container: ModelContainer, today: Day) async -> SidebarGoals {
        let goals = await Task.detached(priority: .userInitiated) { read(container: container, today: today) }.value
        last = goals
        return goals
    }

    nonisolated static func read(container: ModelContainer, today: Day) -> SidebarGoals {
        let context = ModelContext(container)
        let standings = (try? goalStandings(context: context, today: today)) ?? []
        guard let target = try? targetRace(in: context, today: today), let day = Day(iso: target.day) else {
            return SidebarGoals(race: nil, others: standings)
        }
        let race = SidebarRace(name: target.name, day: day, meters: target.distance, goal: standings.first { $0.id == target.id })
        return SidebarGoals(race: race, others: standings.filter { $0.id != target.id })
    }
}
