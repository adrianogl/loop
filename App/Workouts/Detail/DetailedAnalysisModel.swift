import Foundation
import Insights
import Narrative
import Observation
import Storage
import SwiftData
import WorkoutAnalysis

@MainActor @Observable final class DetailedAnalysisModel {
    private(set) var analysis: DetailedAnalysis?
    private(set) var caption = ""
    private(set) var coach = CoachTextState.pending
    private(set) var isLoaded = false

    private let store = GeneratedTextStore()
    private typealias C = DetailedScreenConstants
    private typealias T = DetailedScreenText

    init(activityId: Int64, goalEntries: [WorkoutGoalEntry], plannedMeters: Double?, context: ModelContext) {
        let records = (try? context.fetch(FetchDescriptor<ActivityRecord>(sortBy: [SortDescriptor(\.start, order: .reverse)]))) ?? []
        defer { isLoaded = true }
        guard let record = records.first(where: { $0.activityId == activityId }) else { return }
        let daily = (try? context.fetch(FetchDescriptor<DailyRecord>())) ?? []
        let goals = (try? activeGoals(in: context)) ?? []
        let notes = goalEntries.map { DetailedGoalNote(title: $0.title, status: $0.status, isMet: $0.good, lines: $0.lines) }
        analysis = detailedAnalysis(
            record: record,
            history: records,
            daily: daily,
            goals: notes,
            longGoalKm: goals.filter { $0.goalKind == .continuousLong }.map(\.distanceKm).min(),
            raceGoalKms: goals.filter { $0.goalKind == .time }.map(\.distanceKm),
            plannedMeters: plannedMeters
        )
        caption = analysis.map { T.caption($0, title: record.displayTitle) } ?? ""
    }

    func generateCoach() async {
        guard let facts = analysis.map(DetailedCoach.facts(for:)), !facts.isEmpty else { return }
        let key = [C.coachKey] + facts
        if let cached = store.text(for: key) {
            coach = .generated(cached)
            return
        }
        guard CoachFeedback.isAvailable, let reply = await DetailedCoach.generate(facts) else {
            coach = .fallback(facts.joined(separator: " "))
            return
        }
        let text = reply.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        store.save(text, for: key)
        coach = .generated(text)
    }

    var sourcesText: String? {
        guard let analysis, !analysis.similar.isEmpty else { return nil }
        return String(format: C.sourcesFormat, analysis.similar.count, analysis.readinessDays, analysis.windowDays)
    }

    var tiles: [DetailedMetricTile] {
        analysis?.comparison.map { comparison in comparison.metrics.map { T.tile($0, usesBlocks: comparison.usesBlocks) } } ?? []
    }
}
