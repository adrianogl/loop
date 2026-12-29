import Foundation
import GarminAPI
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct TrainerDayBriefingTests {
    private typealias Render = TrainerPlannedDaySnapshotTests

    private static let today = Day.today()
    private static let sizes: [(name: String, size: CGSize, sizeClass: UIUserInterfaceSizeClass)] = [
        ("ipad-1192", CGSize(width: 1_192, height: 1_500), .regular),
        ("ipad-1590", CGSize(width: 1_590, height: 1_300), .regular),
        ("iphone-440", CGSize(width: 440, height: 2_500), .compact),
    ]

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
    private static let long = TrainerWorkout(
        day: today, kind: .long, title: "Longão 22 km", totalMeters: 22_000,
        steps: [TrainerStep(kind: .steady, meters: 22_000, paceLow: 293, paceHigh: 307)], rationale: ""
    )
    private static let easy = TrainerWorkout(
        day: today, kind: .easy, title: "Soltura 6 km", totalMeters: 6_000,
        steps: [TrainerStep(kind: .steady, meters: 6_000, paceLow: 292, paceHigh: 306)], rationale: ""
    )
    private static let off = TrainerWorkout(day: today, kind: .off, title: "Descanso", totalMeters: 0, steps: [], rationale: "Dia de recuperar.")

    private static func app(_ workout: TrainerWorkout, similar: Bool = true) async throws -> AppModel {
        var plan = Render.plan()
        let index = try #require(plan.workouts.firstIndex { $0.day == today })
        plan.workouts[index] = workout
        let app = try await Render.app(plan, missing: nil)
        let context = ModelContext(app.container)
        if !similar {
            for record in try context.fetch(FetchDescriptor<ActivityRecord>()) { record.workoutName = nil }
        }
        context.insert(DailyRecord(day: today.iso, readinessScore: 72))
        context.insert(RaceRecord(name: "Prova", day: today.adding(days: 64).iso, distance: 21_097.5, goalSeconds: 5_400, priority: .a))
        context.insert(GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400))
        for (offset, meters) in similar ? [(14, 10_000.0), (21, 9_600), (28, 8_900)] : [] {
            let day = today.adding(days: -offset)
            let isLong = workout.kind == .long
            let record = ActivityRecord(
                activityId: Int64(1_000 + offset), typeKey: "running", name: "Corrida", start: TrainerWeekBoard.date(day).addingTimeInterval(25_200),
                distance: isLong ? meters * 2 : meters, duration: isLong ? meters * 0.6 : meters * 0.3
            )
            record.localDay = day.iso
            record.workoutName = workout.title
            record.aerobicTrainingEffect = 3.6 + Double(offset) / 100
            record.activityTrainingLoad = 148
            context.insert(record)
        }
        try context.save()
        return app
    }

    private static func briefing(_ app: AppModel, workout: TrainerWorkout, canChange: Bool = true, course: ResolvedCourse? = nil) throws -> PlannedBriefing {
        let request = TrainerDayBriefingRequest(
            workout: workout, course: course, canChange: canChange,
            week: TrainerDayBriefingLoader.pendingWeek(app.trainer.weekGroups, day: workout.day, today: today), easyBand: app.trainer.easyPaceBand,
            weeklyGoalKm: 60, dataToken: app.dataToken
        )
        return PlannedBriefingBuilder.briefing(TrainerDayBriefingLoader.input(
            request, suggestion: nil, time: app.trainer.timeEstimate(CourseResolver.coursed(workout, course)), zones: app.trainer.planZones, context: ModelContext(app.container), today: today
        ))
    }

    @Test func thresholdShowsEverythingWithoutGarmin() async throws {
        let app = try await Self.app(Self.threshold)
        #expect(app.garminAccount.client == nil)
        let briefing = try Self.briefing(app, workout: Self.threshold)
        #expect(briefing.kind == .intervals)
        #expect(briefing.progression?.hasPrefix("Comece em 4:15") == true)
        #expect(briefing.expected?.rows.map(\.label).contains("Pace da meta de 10 km") == true)
        #expect(briefing.previous.count == 3)
        #expect(briefing.planB.first?.detail == "Faça 4 tiros em vez de 6, no mesmo alvo.")
        #expect(briefing.comparison.isEmpty)
        let time = try #require(app.trainer.timeEstimate(Self.threshold))
        #expect(briefing.stats.map(\.value).contains(RunTimeText.range(time)))
    }

    @Test func loopTextsOfferTheChangeAndNeverMentionTheCoach() async throws {
        let app = try await Self.app(Self.threshold)
        let context = ModelContext(app.container)
        let yesterday = Self.today.adding(days: -1)
        let hard = ActivityRecord(
            activityId: 99, typeKey: "running", name: "Corrida", start: TrainerWeekBoard.date(yesterday).addingTimeInterval(30_000), distance: 9_000, duration: 2_700
        )
        hard.localDay = yesterday.iso
        hard.aerobicTrainingEffect = 4
        context.insert(hard)
        try context.save()
        let changeable = try Self.briefing(app, workout: Self.threshold)
        let fixed = try Self.briefing(app, workout: Self.threshold, canChange: false)
        #expect(changeable.attention.contains { $0.detail.hasSuffix("toque em Mudar este treino.") })
        #expect(fixed.attention.contains { $0.detail.hasSuffix("faça a versão reduzida abaixo.") })
        #expect((changeable.attention + changeable.planB).allSatisfy { !$0.detail.contains("avise o treinador") })
    }

    @Test func longUsesTheEasyBandOfThePlanInTheReducedVersion() async throws {
        let app = try await Self.app(Self.long)
        let band = try #require(app.trainer.easyPaceBand)
        let briefing = try Self.briefing(app, workout: Self.long)
        #expect(briefing.kind == .long)
        #expect(briefing.planB.first?.detail == "Faça 15 km em Z2, a \(WorkoutFormat.clock(band.fastest))–\(WorkoutFormat.clock(band.slowest))/km.")
    }

    @Test func withoutSimilarRunsTheEstimatesDisappear() async throws {
        let briefing = try Self.briefing(try await Self.app(Self.easy, similar: false), workout: Self.easy)
        #expect(briefing.expected == nil)
        #expect(briefing.previous.isEmpty)
    }

    @Test func onlyUpcomingRunsGetTheBriefing() async throws {
        let app = try await Self.app(Self.threshold)
        let row = try #require(app.trainer.visibleRow(for: Self.today.iso))
        #expect(TrainerDayBriefingLoader.isUpcoming(row, today: Self.today))
        #expect(!TrainerDayBriefingLoader.isUpcoming(row, today: Self.today.adding(days: 1)))
        let rest = try #require(try await Self.app(Self.off).trainer.visibleRow(for: Self.today.iso))
        #expect(!TrainerDayBriefingLoader.isUpcoming(rest, today: Self.today))
    }

    @Test func sentWorkoutIsRecognizedAsLoop() async throws {
        let app = try await Self.app(Self.long)
        let store = TrainerSendStore(defaults: try #require(UserDefaults(suiteName: "loop-dia-\(UUID().uuidString)")))
        let plan = PlannedWorkout(id: 7, day: Self.today.iso, title: Self.long.title, estimatedSeconds: 6_000, estimatedMeters: 22_000, steps: [])
        #expect(app.trainer.loopRow(for: plan, store: store) == nil)
        store.record(TrainerSentRecord(workoutId: 7, signature: "x", day: Self.today.iso, kind: .run), key: TrainerSendConstants.runKeyPrefix + Self.today.iso)
        #expect(app.trainer.loopRow(for: plan, store: store)?.id == Self.today.iso)
        let other = PlannedWorkout(id: 8, day: Self.today.iso, title: "Outro", estimatedSeconds: nil, estimatedMeters: nil, steps: [])
        #expect(app.trainer.loopRow(for: other, store: store) == nil)
    }

    @Test func paceGuidanceIgnoresTheTerrainOfTheCourse() async throws {
        let app = try await Self.app(Self.long)
        let course = CourseRouteFixtures.resolved(CourseRouteFixtures.course(meters: 18_210), meters: Self.long.totalMeters)
        let flat = try Self.briefing(app, workout: Self.long)
        let hilly = try Self.briefing(app, workout: Self.long, course: course)
        #expect(hilly.progression?.hasPrefix("Comece perto de 5:17/km e chegue em 5:07/km") == true)
        #expect(hilly.progression == flat.progression)
        #expect(hilly.kind == flat.kind)
    }

    @Test func legAdviceCountsTheRepeatsOfThePlanNotOfTheCourse() async throws {
        let app = try await Self.app(Self.threshold)
        let store = TrainerSendStore(defaults: try #require(UserDefaults(suiteName: "loop-pernas-\(UUID().uuidString)")))
        let course = CourseRouteFixtures.resolved(CourseRouteFixtures.course(meters: 18_210), meters: Self.threshold.totalMeters)
        let coursed = CourseResolver.coursed(Self.threshold, course)
        var sent = TrainerPlannedWorkoutBuilder.plan(coursed, estimate: nil)
        sent.id = 7
        let leg = StrengthLegDay(title: "MMII", sets: 23, legSets: 19)
        store.record(TrainerSentRecord(workoutId: 7, signature: "x", day: Self.today.iso, kind: .run), key: TrainerSendConstants.runKeyPrefix + Self.today.iso)

        let advice = StrengthLegAdvice.text(app.trainer.prescribedSource(.garmin(sent), store: store), leg: leg)

        #expect(sent.steps.allSatisfy { $0.repeats <= 1 })
        #expect(advice?.contains("faça 5 tiros em vez de 6") == true)
    }

    @Test func chatKeepsTheConversationOfTheSentWorkout() {
        let day = Day(year: 2026, month: 12, day: 26)
        #expect(TrainerDayBriefingLoader.chatId(day: day, sentId: nil, counts: [:]) == 20_261_226)
        #expect(TrainerDayBriefingLoader.chatId(day: day, sentId: 7, counts: [:]) == 20_261_226)
        #expect(TrainerDayBriefingLoader.chatId(day: day, sentId: 7, counts: [7: 2]) == 7)
        #expect(TrainerDayBriefingLoader.chatId(day: day, sentId: 7, counts: [7: 2, 20_261_226: 1]) == 20_261_226)
    }

    @Test func screensForTheMockComparison() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        for (name, workout, similar) in [("limiar", Self.threshold, true), ("longao", Self.long, true), ("rodagem", Self.easy, false), ("folga", Self.off, false)] {
            let app = try await Self.app(workout, similar: similar)
            for device in Self.sizes {
                let screen = NavigationStack { TrainerDayScreen(iso: Self.today.iso) }
                try await Render.render(
                    screen.environment(app).modelContainer(app.container), name: "loop-\(name)-\(device.name)", dir: dir, size: device.size, sizeClass: device.sizeClass
                )
            }
        }
    }
}
