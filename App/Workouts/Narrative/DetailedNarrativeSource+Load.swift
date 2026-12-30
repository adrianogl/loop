import Foundation
import Insights
import Storage
import SwiftData

extension DetailedNarrativeSource {
    static func load(activityId: Int64, container: ModelContainer, watch: WatchKind?, plannedMeters: Double? = nil, nextWorkout: String? = nil) -> DetailedNarrativeSource? {
        let context = ModelContext(container)
        let records = (try? context.fetch(FetchDescriptor<ActivityRecord>(sortBy: [SortDescriptor(\.start, order: .reverse)]))) ?? []
        guard let record = records.first(where: { $0.activityId == activityId }) else { return nil }
        let daily = (try? context.fetch(FetchDescriptor<DailyRecord>())) ?? []
        let goals = (try? activeGoals(in: context)) ?? []
        guard let analysis = detailedAnalysis(
            record: record, history: records, daily: daily,
            longGoalKm: goals.filter { $0.goalKind == .continuousLong }.map(\.distanceKm).min(),
            races: (try? raceIndex(in: context, withStrategies: false)) ?? RaceIndex(), plannedMeters: plannedMeters
        ) else { return nil }
        var source = make(analysis: analysis, record: record, history: records, daily: daily.first { $0.day == analysis.current.day.iso }, goals: goals, watch: watch)
        source.nextWorkout = nextWorkout
        return source
    }
}
