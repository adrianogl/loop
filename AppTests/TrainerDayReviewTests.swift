import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerDayReviewTests {
    private typealias Render = TrainerPlannedDaySnapshotTests

    private static let today = Day.today()
    private static let easy = TrainerWorkout(
        day: today, kind: .easy, title: "Rodagem 12 km", totalMeters: 12_000,
        steps: [TrainerStep(kind: .steady, meters: 12_000, paceLow: 290, paceHigh: 304)], paceLow: 290, paceHigh: 304, rationale: ""
    )
    private static let threshold = TrainerWorkout(
        day: today, kind: .threshold, title: "Limiar 10 km", totalMeters: 10_000,
        steps: [
            TrainerStep(kind: .warmup, meters: 2_000, paceLow: 292, paceHigh: 306),
            TrainerStep(kind: .work, repeats: 6, meters: 1_000, paceLow: 250, paceHigh: 256, method: .cruiseIntervals),
            TrainerStep(kind: .recovery, repeats: 5, meters: 0, restSeconds: 120),
            TrainerStep(kind: .cooldown, meters: 2_000, paceLow: 292, paceHigh: 306),
        ],
        rationale: ""
    )
    private static let forecast = PlannedForecast(
        time: RunTimeRange(fastest: 3_480, slowest: 3_660), hasRests: false, heartRate: 142...149, progression: nil, repeatSize: nil, aerobicEffect: nil, load: nil, goal: nil
    )

    private static func run(
        meters: Double = 12_000, seconds: Double = 3_588, heart: Double? = 146, day: Day = today, blocksPace: Double? = nil, blocksHeart: Double? = nil
    ) -> TrainerRun {
        TrainerRun(
            activityId: 1, day: day, meters: meters, seconds: seconds, kind: .easy, averageHeartRate: heart, blocksPaceSeconds: blocksPace, blocksHeartRate: blocksHeart
        )
    }

    private static func values(_ table: PlanDoneTable, _ kind: PlanDoneRowKind) -> [String?] {
        let row = table.rows.first { $0.kind == kind }
        return [row?.title, row?.planned, row?.done, row?.word]
    }

    private static func app(_ workout: TrainerWorkout, similar: Bool = true) async throws -> AppModel {
        var plan = Render.plan()
        let index = try #require(plan.workouts.firstIndex { $0.day == today })
        plan.workouts[index] = workout
        let app = try await Render.app(plan, missing: nil, ranToday: true)
        let context = ModelContext(app.container)
        for record in try context.fetch(FetchDescriptor<ActivityRecord>()) {
            if record.localDay == today.iso {
                record.averageHR = 146
                record.aerobicTrainingEffect = 4.9
                record.activityTrainingLoad = 400
            } else if !similar {
                record.workoutName = nil
            }
        }
        for offset in similar ? [14, 21, 28] : [] {
            let day = today.adding(days: -offset)
            let record = ActivityRecord(
                activityId: Int64(1_000 + offset), typeKey: "running", name: "Corrida", start: TrainerWeekBoard.date(day).addingTimeInterval(25_200),
                distance: workout.totalMeters, duration: workout.totalMeters * 0.3
            )
            record.localDay = day.iso
            record.workoutName = workout.title
            record.averageHR = 142 + Double(offset) / 7
            record.aerobicTrainingEffect = 3.2
            record.activityTrainingLoad = 130
            context.insert(record)
        }
        try context.save()
        await app.trainer.load()
        return app
    }

    private static func review(_ app: AppModel) throws -> TrainerDayReview {
        let row = try #require(app.trainer.visibleRow(for: today.iso))
        #expect(TrainerDayReviewLoader.isReviewable(row))
        let request = TrainerDayReviewRequest(workout: row.workout, run: try #require(row.run), easyBand: app.trainer.easyPaceBand, dataToken: app.dataToken)
        return TrainerDayReviewLoader.load(
            request, time: app.trainer.timeEstimate(row.workout), zones: app.trainer.planZones, context: ModelContext(app.container), today: today
        )
    }

    @Test func comparesTheFourNumbersOfTheRun() {
        let table = TrainerDayReviewBuilder.table(Self.easy, run: Self.run(), forecast: Self.forecast, timerSeconds: 3_700)
        #expect(table.rows.map(\.kind) == [.distance, .time, .pace, .heartRate])
        #expect(Self.values(table, .distance) == ["Distância", "12 km", "12 km", "igual"])
        #expect(Self.values(table, .time).suffix(2) == ["59:48", "dentro"])
        #expect(Self.values(table, .pace) == ["Pace", "4:50–5:04", "4:59", "dentro"])
        #expect(Self.values(table, .heartRate) == ["FC média", "142–149", "146", "dentro"])
    }

    @Test func saysHowFarTheRunWasFromThePlan() {
        let table = TrainerDayReviewBuilder.table(Self.easy, run: Self.run(meters: 10_000, seconds: 2_800, heart: 155), forecast: Self.forecast, timerSeconds: nil)
        #expect(Self.values(table, .distance).last == "2 km abaixo")
        #expect(Self.values(table, .pace).last == "10 s mais rápido")
        #expect(Self.values(table, .heartRate).last == "6 acima")
    }

    @Test func repeatsCompareTheBlockAndNotTheWholeRun() {
        let table = TrainerDayReviewBuilder.table(
            Self.threshold, run: Self.run(meters: 10_000, seconds: 2_760, heart: 150, blocksPace: 253, blocksHeart: 167), forecast: Self.forecast, timerSeconds: nil
        )
        #expect(Self.values(table, .pace) == ["Pace dos tiros", "4:10–4:16", "4:13", "dentro"])
        #expect(Self.values(table, .heartRate).prefix(3) == ["FC média dos tiros", "142–149", "167"])
    }

    @Test func mixedPacesWithoutBlocksHaveNoPlannedPace() {
        let table = TrainerDayReviewBuilder.table(Self.threshold, run: Self.run(meters: 10_000, seconds: 2_760), forecast: Self.forecast, timerSeconds: nil)
        #expect(Self.values(table, .pace) == ["Pace", nil, "4:36", nil])
    }

    @Test func missingHeartRateDropsTheRow() {
        let table = TrainerDayReviewBuilder.table(Self.easy, run: Self.run(heart: nil), forecast: Self.forecast, timerSeconds: nil)
        #expect(table.rows.map(\.kind) == [.distance, .time, .pace])
    }

    @Test func expectationUsesOnlyTheRunsBeforeIt() async throws {
        let review = try Self.review(try await Self.app(Self.easy))
        #expect(review.day == Self.today)
        #expect(review.briefing.previous.count == 3)
        #expect(review.briefing.previous.allSatisfy { $0.day < Self.today })
        let expected = try #require(review.briefing.expected)
        #expect(expected.rows.contains { $0.value == "130" })
        #expect(!expected.rows.contains { $0.value.contains("4,9") || $0.value.contains("400") })
    }

    @Test func withoutSimilarRunsOnlyTheTableStays() async throws {
        let review = try Self.review(try await Self.app(Self.easy, similar: false))
        #expect(review.briefing.previous.isEmpty)
        #expect(review.briefing.expected == nil)
        #expect(Self.values(review.table, .heartRate) == ["FC média", nil, "146", nil])
    }

    @Test func screensForTheMockComparison() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let sizes: [(String, CGSize, UIUserInterfaceSizeClass)] = [
            ("ipad-871", CGSize(width: 871, height: 1_100), .regular), ("ipad-992", CGSize(width: 992, height: 1_000), .regular),
            ("iphone-440", CGSize(width: 440, height: 1_700), .compact),
        ]
        for (name, workout, similar) in [("rodagem", Self.easy, true), ("limiar", Self.threshold, true), ("sem-parecidos", Self.easy, false)] {
            let app = try await Self.app(workout, similar: similar)
            for (device, size, sizeClass) in sizes {
                try await Render.render(
                    NavigationStack { TrainerDayScreen(iso: Self.today.iso) }.environment(app).modelContainer(app.container),
                    name: "depois-\(name)-\(device)", dir: dir, size: size, sizeClass: sizeClass
                )
            }
            try await Render.render(
                TrainerDayScreen(iso: Self.today.iso).environment(\.isInWeekSplit, true).environment(app).modelContainer(app.container),
                name: "depois-\(name)-dividido", dir: dir, size: CGSize(width: 640, height: 1_300), sizeClass: .regular
            )
        }
    }
}
