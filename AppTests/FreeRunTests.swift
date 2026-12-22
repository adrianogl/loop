import Foundation
import Insights
import Storage
import SwiftData
import Sync
import Testing
import LoopCore
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct FreeRunTests {
    private typealias F = WorkoutDetailFixtures

    private static func store(currentHeartRate: Int = 159, similar: Bool = true) throws -> ModelContainer {
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(F.run(id: 1, meters: 8_000, structure: F.freeStructure(kilometers: 8, hr: currentHeartRate)))
        if similar {
            for (index, daysAgo) in [7.0, 14, 21, 28].enumerated() {
                context.insert(F.run(id: Int64(index + 2), daysAgo: daysAgo, meters: 8_000, structure: F.freeStructure(kilometers: 8, hr: 150)))
            }
        }
        context.insert(F.run(id: 20, daysAgo: 3, meters: 5_900, workoutName: "Tiros 3 x 1 km", structure: F.intervalStructure()))
        try context.save()
        return container
    }

    private static func record(_ id: Int64, in container: ModelContainer) throws -> ActivityRecord {
        try #require(try ModelContext(container).fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.activityId == id })).first)
    }

    private static let efficiency = FreeRunEfficiency(
        comparisons: 4, ratio: -0.05, trend: .lessEfficient, shortestMeters: 7_100, longestMeters: 8_900, heartRate: 154, expectedHeartRate: 148
    )

    @Test func freeRunGetsEfficiencyInsteadOfScore() throws {
        let container = try Self.store()
        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<ActivityRecord>(sortBy: [SortDescriptor(\.start, order: .reverse)]))
        let analysis = WorkoutAnalysisContext.build(record: try Self.record(1, in: container), records: records, in: context)

        #expect(analysis.isFreeRun)
        #expect(analysis.score == nil)
        #expect(analysis.efficiency?.comparisons == 4)
        #expect(analysis.efficiency?.trend == .lessEfficient)
        #expect(analysis.efficiency?.expectedHeartRate == 150)
    }

    @Test func prescribedRunKeepsItsScore() throws {
        let container = try Self.store()
        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<ActivityRecord>(sortBy: [SortDescriptor(\.start, order: .reverse)]))
        let analysis = WorkoutAnalysisContext.build(record: try Self.record(20, in: container), records: records, in: context)

        #expect(!analysis.isFreeRun)
        #expect(analysis.score != nil)
        #expect(analysis.efficiency == nil)
    }

    @Test func scoreStoreKeepsOldScoreOfFreeRunAndListHidesIt() async throws {
        let container = try Self.store()
        let context = ModelContext(container)
        let old = try #require(try context.fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.activityId == 2 })).first)
        old.scoreValue = 12
        try context.save()

        await ScoreStore.refresh(container: container, ids: nil)

        #expect(try Self.record(1, in: container).scoreValue == nil)
        #expect(try Self.record(2, in: container).scoreValue == 12)
        #expect(try Self.record(20, in: container).scoreValue != nil)
        let records = try ModelContext(container).fetch(FetchDescriptor<ActivityRecord>())
        let rows = WorkoutListModel.rows(records: records)
        #expect(rows.first { $0.activityId == 2 }?.score == nil)
        #expect(rows.first { $0.activityId == 2 }?.isFreeRun == true)
        #expect(rows.first { $0.activityId == 20 }?.score != nil)
        #expect(rows.first { $0.activityId == 20 }?.isFreeRun == false)
    }

    @Test func raceIsNotFreeAndKeepsItsScore() throws {
        let record = F.run(id: 1, meters: 10_000, structure: F.freeStructure(kilometers: 10))
        record.scoreValue = 80
        let races = RaceIndex(results: [1: RaceTarget(distance: 10_000)])

        let row = WorkoutListModel.row(record, races: races)

        #expect(!row.isFreeRun)
        #expect(row.score == 80)
    }

    @Test func noticeTitleUsesTheEfficiencyLine() throws {
        guard case .ready(let content) = WorkoutNotice.status(activityId: 1, in: ModelContext(try Self.store())) else {
            Issue.record("aviso não ficou pronto")
            return
        }
        #expect(content.title == "Corrida · ↘\u{FE0E} 6% menos eficiente")
        #expect(!content.title.contains("nota"))
    }

    @Test func noticeWithoutSimilarRunsHasOnlyTheName() throws {
        guard case .ready(let content) = WorkoutNotice.status(activityId: 1, in: ModelContext(try Self.store(similar: false))) else {
            Issue.record("aviso não ficou pronto")
            return
        }
        #expect(content.title == "Corrida")
    }

    @Test func stravaSummaryUsesTheEfficiencyLine() throws {
        let input = StravaSummaryInput(kind: .easy, kilometers: 8, paceSeconds: 331, isFreeRun: true, efficiency: Self.efficiency)

        #expect(StravaSummaryBuilder.text(input) == "Rodagem | 8,0 km @ 5:31/km · ↘\u{FE0E} 5% menos eficiente\nvia https://loop.aglv.dev")
    }

    @Test func stravaPayloadOfFreeRunIsReadyWithoutScore() throws {
        let payload = try #require(StravaSummaryLoader.payload(activityId: 1, in: ModelContext(try Self.store())))

        #expect(payload.scored)
        #expect(payload.text.contains("menos eficiente"))
        #expect(!payload.text.contains("nota"))
    }

    @Test func trendTextsAndLanes() {
        var stable = Self.efficiency
        stable.trend = .stable
        var better = Self.efficiency
        better.trend = .moreEfficient
        better.ratio = 0.03

        #expect(FreeRunText.trend(Self.efficiency) == "↘\u{FE0E} 5% menos eficiente")
        #expect(FreeRunText.trend(better) == "↗\u{FE0E} 3% mais eficiente")
        #expect(FreeRunText.trend(stable) == "= estável")
        let lanes = FreeRunText.lanes(Self.efficiency)
        #expect(lanes.map(\.title) == ["Eficiência", "FC no mesmo ritmo"])
        #expect(lanes[0].detail == "contra 4 corridas livres de 7 a 9 km nos últimos 90 dias")
        #expect(lanes[1].detail == "últimas 4: 148 bpm")
        #expect(lanes[1].value == "154")
        #expect(FreeRunText.lanes(nil).isEmpty)
    }

    @Test func headlineHasDistancePaceAndHeartRate() {
        let compared = FreeRunText.headline(meters: 8_000, seconds: 2_648, heartRate: 154, efficiency: Self.efficiency)
        let alone = FreeRunText.headline(meters: 8_000, seconds: 2_648, heartRate: 154, efficiency: nil)

        #expect(compared == FreeRunHeadline(primary: "8,0 km a 5:31/km.", secondary: "FC 6 bpm acima das corridas parecidas."))
        #expect(alone == FreeRunHeadline(primary: "8,0 km a 5:31/km.", secondary: "FC média 154 bpm."))
    }
}
