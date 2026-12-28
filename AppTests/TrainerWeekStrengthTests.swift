import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import Testing
@testable import loop

@MainActor
@Suite(.serialized) struct TrainerWeekStrengthTests {
    private typealias P = TrainerPlannedDaySnapshotTests
    private static let monday = Day.today().isoWeekStart

    @Test func weekStrengthUsesDoneMinutesAndFallsBackToThePlan() async throws {
        let app = try await P.app(P.plan(), missing: nil)
        let context = ModelContext(app.container)
        for (id, seconds) in [(Int64(900), 1_920.0), (901, 900), (902, 120)] {
            let record = ActivityRecord(
                activityId: id, typeKey: "strength_training", name: "Core", start: TrainerWeekBoard.date(Self.monday).addingTimeInterval(Double(id) * 60),
                distance: nil, duration: seconds
            )
            record.localDay = Self.monday.iso
            context.insert(record)
        }
        try context.save()
        await app.trainer.saveStrengthPlan(
            StrengthPlan(objective: .strength, sessions: TrainerStrengthLaneFixtures.planSessions, start: Self.monday, validity: .weeks(8), builder: .trainer)
        )

        let week = app.trainer.weekStrength(from: Self.monday)
        let sunday = Self.monday.adding(days: 6)
        let line = try #require(app.trainer.row(for: sunday.iso)?.strength.first)
        let workout = try #require(app.trainer.strengthWorkout(sessionId: line.id, day: sunday))

        #expect(week[Self.monday]?.minutes == 47)
        #expect(week[Self.monday]?.isDone == true)
        #expect(week[sunday] == DSWeekStrength(title: line.name, minutes: Int(workout.estimatedMinutes.rounded()), isDone: false))
        #expect(week[Self.monday.adding(days: 3)] == nil)
        #expect(SidebarWeekText.summary(app.trainer)?.bars.compactMap(\.strength).count == 4)

        let prefs = TrainerStrengthPrefsStore()
        let previous = prefs.load()
        defer { prefs.save(previous) }
        let revision = app.trainer.weekStrengthCache?.key
        _ = app.trainer.weekStrength(from: Self.monday)
        #expect(app.trainer.weekStrengthCache?.key == revision)
        prefs.setPain([.knee])
        _ = app.trainer.weekStrength(from: Self.monday)
        #expect(app.trainer.weekStrengthCache?.key != revision)

        await app.trainer.endStrengthPlan()
        #expect(app.trainer.weekStrength(from: Self.monday)[sunday] == nil)
    }
}
