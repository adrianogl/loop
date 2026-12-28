import Foundation
import Insights
import Observation
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite(.serialized) struct TrainerStrengthLaneSnapshotTests {
    private typealias P = TrainerPlannedDaySnapshotTests
    private typealias F = TrainerStrengthLaneFixtures
    private static let monday = Day.today().isoWeekStart

    @Test func strengthHasItsOwnLineInTheWeek() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let programStore = StrengthProgramStore()
        let previous = programStore.load()
        programStore.save(StrengthProgramCache(program: F.program, known: F.program.workouts))
        defer { programStore.save(previous) }
        StrengthSetsStore().save(StrengthSetsRecord(activityId: 900, origin: .live, plan: StrengthPageBuilder.plan(StrengthPageFixtures.workout), done: StrengthPageFixtures.record()?.done ?? [:]))
        var plan = P.plan()
        plan.strength = F.mfitSessions
        let app = try await P.app(plan, missing: nil, ranToday: true)
        let context = ModelContext(app.container)
        let record = ActivityRecord(
            activityId: 900, typeKey: "strength_training", name: "Core e mobilidade",
            start: TrainerWeekBoard.date(Self.monday).addingTimeInterval(64_800), distance: nil, duration: 1_920
        )
        record.localDay = Self.monday.iso
        record.averageHR = 104
        context.insert(record)
        try context.save()
        await app.trainer.saveStrengthPlan(StrengthPlan(objective: .strength, sessions: F.planSessions, start: Self.monday, validity: .weeks(8), builder: .trainer))
        let rows = try #require(app.trainer.weekGroups.first { $0.start == Self.monday }?.rows)
        #expect(rows[0].strength.first?.activityId == 900)
        #expect(rows[2].strength.map(\.source) == [.mfit, .trainer])
        let planned = try #require(rows[1].strength.first)
        let mfit = try #require(rows[2].strength.first)
        let session = TrainerWeekStrength(dayIso: rows[1].id, line: planned)
        #expect(app.trainer.strengthPreviews([session])[session.id]?.adjustedName == TrainerStrengthText.focusName(.core))
        await confirmation { refreshed in
            withObservationTracking { _ = app.trainer.strengthPreviews([session]) } onChange: { refreshed() }
            app.trainer.strengthChanged()
        }
        let routes: [(String, [TrainerRoute])] = [
            ("semana", []), ("corrida", [.day(rows[1].id)]), ("planejada", [.strengthDay(rows[1].id, planned.id)]), ("feita", [.workout(900)]),
            ("mfit", [.strengthDay(rows[2].id, mfit.id)]),
        ]
        let sizes: [(String, CGSize, UIUserInterfaceSizeClass)] = [
            ("iphone-440", CGSize(width: 440, height: 1_500), .compact), ("ipad-1024", CGSize(width: 1_024, height: 1_366), .regular), ("ipad-1192", CGSize(width: 1_192, height: 1_500), .regular),
            ("ipad-1270", CGSize(width: 1_270, height: 1_000), .regular), ("ipad-1590", CGSize(width: 1_590, height: 1_192), .regular),
        ]
        for (name, path) in routes {
            for (device, size, sizeClass) in sizes {
                try await P.render(
                    PlanHost(path: path).environment(app).modelContainer(app.container), name: "forca-\(name)-\(device)", dir: dir, size: size, sizeClass: sizeClass, wait: .seconds(4)
                )
            }
        }
        try await P.render(
            PlanHost(path: []).environment(\.dynamicTypeSize, .accessibility3).environment(app).modelContainer(app.container), name: "forca-letra-grande", dir: dir,
            size: CGSize(width: 440, height: 2_600), sizeClass: .compact
        )
        await app.trainer.endStrengthPlan()
    }
}
