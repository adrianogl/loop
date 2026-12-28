import FITReader
import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct WorkoutHeaderActionsSnapshotTests {
    private typealias Render = TrainerPlannedDaySnapshotTests

    @Test func menuFollowsThePlaceWhereTheRunOpens() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let app = try await Render.app(Render.plan(), missing: nil)
        let today = Day.today()
        let planned = try Self.insert(id: 501, day: today, app: app)
        let free = try Self.insert(id: 502, day: today.adding(days: -60), app: app)
        await app.trainer.load()
        let size = CGSize(width: 1_192, height: 700)
        let cases: [(String, AnyView)] = [
            ("plano-planejado", AnyView(PlanHost(path: [.day(today.iso)]))), ("plano-feito", AnyView(PlanHost(path: [.workout(planned)]))),
            ("plano-livre", AnyView(PlanHost(path: [.workout(free)]))), ("fora-do-plano", AnyView(NavigationStack(path: .constant(["feito"])) { Color.clear.navigationDestination(for: String.self) { _ in WorkoutDetailView(activityId: planned) } })),
        ]
        for (name, view) in cases {
            try await Render.render(view.environment(app).modelContainer(app.container), name: "menu-\(name)", dir: dir, size: size, sizeClass: .regular)
        }
        let phone = PlanHost(path: [.workout(planned)])
        try await Render.render(
            phone.environment(app).modelContainer(app.container), name: "menu-iphone", dir: dir, size: CGSize(width: 440, height: 700), sizeClass: .compact
        )
    }

    private static func insert(id: Int64, day: Day, app: AppModel) throws -> Int64 {
        let record = DetailedNarrativeFixtures.record(WorkoutPageFixtures.easy, name: "Rodagem", id: id, daysAgo: 0)
        record.start = TrainerWeekBoard.date(day).addingTimeInterval(25_200)
        record.localDay = day.iso
        app.container.mainContext.insert(record)
        try app.container.mainContext.save()
        return id
    }
}
