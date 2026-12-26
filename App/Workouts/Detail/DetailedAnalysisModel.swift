import Foundation
import Insights
import Observation
import Storage
import SwiftData
import WorkoutAnalysis

@MainActor @Observable final class DetailedAnalysisModel {
    private(set) var analysis: DetailedAnalysis?
    private(set) var caption = ""
    private(set) var blocks: [DetailedBlock] = []
    private(set) var isLoaded = false

    private typealias C = DetailedScreenConstants
    private typealias T = DetailedScreenText

    init(activityId: Int64, goalEntries: [WorkoutGoalEntry], plannedMeters: Double?, context: ModelContext) {
        let records = (try? context.fetch(FetchDescriptor<ActivityRecord>(sortBy: [SortDescriptor(\.start, order: .reverse)]))) ?? []
        defer { isLoaded = true }
        guard let record = records.first(where: { $0.activityId == activityId }) else { return }
        let daily = (try? context.fetch(FetchDescriptor<DailyRecord>())) ?? []
        let goals = (try? activeGoals(in: context)) ?? []
        let notes = goalEntries.map { DetailedGoalNote(title: $0.title, status: $0.verdict == nil ? $0.status : nil, isMet: $0.good, lines: $0.lines) }
        analysis = detailedAnalysis(
            record: record,
            history: records,
            daily: daily,
            goals: notes,
            longGoalKm: goals.filter { $0.goalKind == .continuousLong }.map(\.distanceKm).min(),
            raceGoalKms: goals.filter { $0.goalKind == .time }.map(\.distanceKm),
            plannedMeters: plannedMeters
        )
        blocks = analysis?.work.map { DetailedBlockBuilder.blocks($0.blocks) } ?? []
        caption = analysis.map { T.caption($0, title: record.displayTitle) } ?? ""
    }

    func coach(narrative: DetailedNarrative?, status: DetailedNarrativeStatus) -> CoachText? {
        guard let analysis else { return nil }
        if let summary = narrative?.summary { return CoachText(text: summary, mark: .gemini) }
        return CoachText(text: DetailedNarrativeFallback.summary(analysis, blocks: blocks), mark: Self.mark(status))
    }

    func blockTexts(narrative: DetailedNarrative?) -> [String: CoachText] {
        blocks.reduce(into: [:]) { result, block in
            result[block.id] = narrative?.blocks[block.id].map { CoachText(text: $0, mark: .gemini) }
                ?? CoachText(text: DetailedNarrativeFallback.text(block), mark: .app)
        }
    }

    private static func mark(_ status: DetailedNarrativeStatus) -> CoachTextMark {
        switch status {
        case .writing: .waiting
        case .limit: .limit
        case .app: .app
        }
    }

    var sourcesText: String? {
        guard let analysis, !analysis.similar.isEmpty else { return nil }
        let similar = analysis.similar.count == 1 ? C.similarOne : String(format: C.similarFormat, analysis.similar.count)
        let days = analysis.readinessDays == 1 ? C.readinessDayOne : String(format: C.readinessDaysFormat, analysis.readinessDays)
        return String(format: C.sourcesFormat, similar, days, analysis.windowDays)
    }

    var tiles: [DetailedMetricTile] {
        analysis?.comparison.map { comparison in comparison.metrics.map { T.tile($0, usesBlocks: comparison.usesBlocks) } } ?? []
    }
}
