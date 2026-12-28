import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import Testing
@testable import loop

final class WeekClosingClock: @unchecked Sendable {
    var day: Day

    init(_ day: Day) {
        self.day = day
    }
}

@MainActor
struct WeekClosingFixture {
    static let planStart = Day(iso: "2026-11-09")!
    static let closed = planStart.adding(days: 35)
    static let next = closed.adding(days: 7)
    static let structure: [Int: TrainerDayKind] = [1: .off, 2: .threshold, 3: .easy, 4: .vo2max, 5: .easy, 6: .easy, 7: .long]
    static let target = TrainerTarget(kind: .race, name: "Meia", date: planStart.adding(days: 12 * 7), distanceMeters: 21_097.5, goalSeconds: 5_940)

    let app: AppModel
    let clock: WeekClosingClock

    static let sessions = [
        TrainerStrengthSession(weekday: 1, group: .lower, legLoad: .light, name: "Inferiores", source: .trainer, minutes: 50),
        TrainerStrengthSession(weekday: 4, group: .upper, legLoad: .light, name: "Superiores", source: .trainer, minutes: 45),
    ]

    static func noon(_ day: Day) -> Date {
        day.chartDate.addingTimeInterval(43_200)
    }

    static func make(
        today: Day = next, long: Bool = true, strength: Bool = true, plan hasPlan: Bool = true, published: Bool = true, watch: WatchKind = .garmin,
        synced: Date? = .now
    ) async throws -> WeekClosingFixture {
        let clock = WeekClosingClock(today)
        let id = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appending(path: "closing-\(id)", directoryHint: .isDirectory)
        let scope = AccountScope(id: id, supportRoot: root.appending(path: "support"), cachesRoot: root.appending(path: "caches"), keychain: { _ in MemoryKeyStore(nil) })
        scope.prepare()
        watch.store(in: scope.defaults)
        let defaults = UserDefaults(suiteName: "closing-\(id)")!
        let container = try TrainingSchema.container(inMemory: true)
        let plan = plan(strength: strength)
        try insertHistory(plan, long: long, strength: strength, synced: synced, in: container)
        let app = try AppModel(
            container: container, scope: scope, keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil),
            watchTokenStore: MemoryKeyStore(nil), garminSessionStore: MemoryKeyStore(nil), mfitTokenStore: MemoryKeyStore(nil), geminiKeyStore: MemoryKeyStore(nil),
            remoteDefaults: defaults, trainerStore: TrainerStore(url: root.appending(path: "trainer.json"), defaults: defaults),
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { clock.day }
        )
        if hasPlan { app.trainer.persist(plan) }
        if published {
            WeeklyPublishStore(defaults: app.trainer.defaults).markPublished(next)
            app.trainer.reloadPublishedWeek()
        }
        if strength {
            try StrengthPlanStore(url: scope.strengthPlanURL, stamps: nil).save(StrengthPlan(
                objective: .strength, sessions: Self.sessions, start: planStart, validity: .untilDate(planStart.adding(days: 100)), builder: .trainer
            ))
            await app.trainer.reloadRemoteStrengthPlan()
        }
        await app.trainer.load()
        return WeekClosingFixture(app: app, clock: clock)
    }

    static func plan(strength: Bool = true) -> TrainerPlan {
        TrainerEngine.create(
            target: target, structure: structure,
            strength: strength ? sessions : [],
            history: TrainerHistory(runs: []), today: planStart, now: noon(planStart), startMeters: 52_000, peakMeters: 70_000,
            paceOverrides: [.easy: 300, .long: 298, .threshold: 252]
        )
    }

    private static func insertHistory(_ plan: TrainerPlan, long: Bool, strength: Bool, synced: Date?, in container: ModelContainer) throws {
        let context = container.mainContext
        let scores = [92, 88, 84, 90, 86, 81]
        var id: Int64 = 1
        for (index, workout) in plan.workouts.filter({ $0.kind != .off && $0.day < next }).sorted(by: { $0.day < $1.day }).enumerated() {
            if !long, workout.day == closed.adding(days: 6) { continue }
            let pace = workout.kind == .threshold || workout.kind == .vo2max ? 278.0 : 302
            let run = ActivityRecord(
                activityId: id, typeKey: "running", name: "Corrida", start: workout.day.chartDate.addingTimeInterval(25_200), distance: workout.totalMeters,
                duration: workout.totalMeters / 1_000 * pace, movingDuration: workout.totalMeters / 1_000 * pace,
                averageHR: workout.kind == .easy || workout.kind == .long ? 140 : 158, activityTrainingLoad: 90, localDay: workout.day.iso, workoutName: "Corrida",
                thresholdZoneSeconds: zones(workout, seconds: workout.totalMeters / 1_000 * pace)
            )
            run.scoreValue = scores[index % scores.count]
            context.insert(run)
            id += 1
        }
        if strength {
            for (offset, seconds, heartRate) in [(0, 3_120.0, 112.0), (3, 2_640, 104)] {
                let day = closed.adding(days: offset)
                context.insert(ActivityRecord(
                    activityId: id, typeKey: "strength_training", name: "Força", start: day.chartDate.addingTimeInterval(64_800), duration: seconds,
                    movingDuration: seconds, averageHR: heartRate, localDay: day.iso
                ))
                id += 1
            }
        }
        for offset in -28..<7 {
            context.insert(DailyRecord(
                day: closed.adding(days: offset).iso, restingHR: 48, stressAvg: 25, bodyBatteryMin: 20, bodyBatteryMax: 90, hrvLastNight: 62, hrvBalancedLow: 55,
                hrvBalancedUpper: 72, sleepSeconds: 25_500, readinessScore: 72
            ))
        }
        let state = SyncState()
        state.firstLoadCompleted = true
        state.lastSync = synced
        context.insert(state)
        try context.save()
    }

    private static func zones(_ workout: TrainerWorkout, seconds: Double) -> [Double] {
        let shares: [Double] = switch workout.kind {
        case .threshold: [0.05, 0.4, 0.05, 0.5, 0]
        case .vo2max: [0.1, 0.5, 0.05, 0.05, 0.3]
        default: [0.1, 0.85, 0.05, 0, 0]
        }
        return shares.map { $0 * seconds }
    }

    func refresh(_ start: Day = closed) async {
        await app.refreshClosing(start, now: Self.noon(clock.day))
    }

    var stored: WeekClosing? {
        WeekClosingStore(url: app.scope.weekClosingsURL, stamps: nil).document().weeks.first { $0.start == Self.closed.iso }
    }

    func store(_ closing: WeekClosing) {
        WeekClosingStore(url: app.scope.weekClosingsURL, stamps: nil).save(closing)
    }

    func syncActivities() throws {
        let context = app.trainer.container.mainContext
        try context.fetch(FetchDescriptor<SyncState>()).forEach { $0.lastSync = .now }
        try context.save()
    }

    func email(trigger: WeeklyPublishTrigger = .time) async throws -> WeeklyEmailPayload {
        let pending = WeeklyPendingEmail(week: Self.next.iso, closed: Self.closed.iso, trigger: trigger, publishedAt: Self.noon(clock.day))
        let data = try #require(await app.emailBody(pending, closed: Self.closed, next: Self.next, report: app.closedReport(Self.closed), text: nil))
        return try JSONDecoder().decode(WeeklyEmailPayload.self, from: data)
    }

    func rows(_ closing: WeekClosing) -> WeekClosingRows {
        let context = app.trainer.container.mainContext
        let from = TrainerWeekBoard.date(Self.closed)
        let records = ((try? context.fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= from }))) ?? [])
        return WeekClosingRowsBuilder.rows(
            closing, group: app.trainer.weekGroups.first { $0.start == Self.closed }, done: WorkoutListModel.rows(records: records, timeline: [:], races: RaceIndex()),
            today: clock.day
        )
    }
}
