import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct WorkoutsHubSplitTests {
    private final class Box { var path: [TrainerRoute] = [] }

    private struct Host: View {
        let box: Box
        @State var path: [TrainerRoute]

        var body: some View {
            WorkoutsHubView(trainerPath: $path).onChange(of: path, initial: true) { box.path = path }
        }
    }

    private func path(after start: [TrainerRoute], widths: [CGFloat], app: AppModel) async throws -> [TrainerRoute] {
        let box = Box()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.traitOverrides.horizontalSizeClass = .regular
        window.rootViewController = UIHostingController(rootView: Host(box: box, path: start).environment(app).modelContainer(app.container))
        for width in widths {
            window.frame = CGRect(x: 0, y: 0, width: width, height: 1_000)
            window.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(900))
        }
        window.isHidden = true
        return box.path
    }

    @Test func workoutMovesIntoThePlanAndComesBackWhenTheSpaceShrinks() async throws {
        let plan = TrainerPlannedDaySnapshotTests.plan()
        let app = try await TrainerPlannedDaySnapshotTests.app(plan, missing: nil)
        let week = try #require(app.trainer.splitWeek)
        let day = TrainerRoute.day(try #require(plan.workouts.first { $0.day.weekStart == week && $0.kind == .long }).day.iso)
        #expect(try await path(after: [day], widths: [1_590], app: app) == [])
        #expect(try await path(after: [day], widths: [1_590, 872], app: app) == [day])
        #expect(try await path(after: [day], widths: [872], app: app) == [day])
        #expect(try await path(after: [day], widths: [872, 1_590], app: app) == [])
        #expect(try await path(after: [], widths: [1_590, 872], app: app) == [])
        #expect(try await path(after: [.strength], widths: [1_590], app: app) == [.strength])
    }
}
