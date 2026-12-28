import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerPlannedDaySnapshotTests {
    private static let monday = Day.today().isoWeekStart
    private static let today = Day.today()
    private static let sizes: [(name: String, size: CGSize, sizeClass: UIUserInterfaceSizeClass)] = [
        ("ipad-1192", CGSize(width: 1_192, height: 1_000), .regular),
        ("ipad-1366", CGSize(width: 1_366, height: 1_000), .regular),
        ("ipad-1270", CGSize(width: 1_270, height: 1_000), .regular),
        ("ipad-1590", CGSize(width: 1_590, height: 1_000), .regular),
        ("iphone-440", CGSize(width: 440, height: 1_500), .compact),
    ]

    static func plan(hills: Bool = false) -> TrainerPlan {
        let target = TrainerTarget(kind: .race, name: "Prova", date: monday.adding(days: 16 * 7 - 1), distanceMeters: 21_097.5, goalSeconds: 5_400)
        var plan = TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: []), today: monday, now: .now,
            startMeters: 60_000, peakMeters: 75_000, paceOverrides: [.easy: 300, .long: 300, .threshold: 250], start: monday, hills: hills
        )
        plan.paceOverrides = [:]
        if let index = plan.workouts.firstIndex(where: { $0.kind == .vo2max }) { plan.workouts[index].edited = true }
        return plan
    }

    static func app(_ plan: TrainerPlan, missing: Day?, ranToday: Bool = false) async throws -> AppModel {
        let defaults = try #require(UserDefaults(suiteName: "planejado-\(UUID().uuidString)"))
        let store = TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults)
        try store.save(plan)
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        for (index, workout) in plan.workouts.filter({ ($0.day < today || (ranToday && $0.day == today)) && $0.kind != .off && $0.day != missing }).enumerated() {
            let record = ActivityRecord(
                activityId: Int64(index + 1), typeKey: "running", name: "Corrida", start: TrainerWeekBoard.date(workout.day).addingTimeInterval(25_200),
                distance: workout.totalMeters, duration: workout.totalMeters * 0.3
            )
            record.localDay = workout.day.iso
            record.scoreValue = 95
            record.workoutName = workout.title
            context.insert(record)
        }
        try context.save()
        let app = AppModel(
            container: container, keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            remoteDefaults: defaults, trainerStore: store, remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false
        )
        await app.trainer.load()
        return app
    }

    @Test func pastDayKeepsTheTimeEstimateAndLosesTheGelPlan() async throws {
        let app = try await Self.app(Self.plan(), missing: nil)
        let workout = TrainerWorkout(
            day: Self.today.adding(days: -1), kind: .long, title: "Longão 20 km", totalMeters: 20_000,
            steps: [TrainerStep(kind: .steady, meters: 20_000, paceLow: 293, paceHigh: 307)], rationale: ""
        )
        #expect(app.trainer.timeEstimate(workout) != nil)
        #expect(app.trainer.gelPlan(workout, run: nil, grams: 20) == nil)
        var next = workout
        next.day = Self.today
        #expect(app.trainer.gelPlan(next, run: nil, grams: 20) != nil)
    }

    @Test func editedComesAfterTheWeekWithoutExclamationMark() throws {
        #expect(TrainerDayScreenText.context([], edited: nil) == nil)
        #expect(TrainerDayScreenText.context(["Semana 6"], edited: TrainerText.editedStatus) != nil)
        #expect(!TrainerText.editedStatus.contains("!"))
    }

    @Test func screensForTheMockComparison() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let plan = Self.plan()
        let week = plan.workouts.filter { $0.day.isoWeekStart == Self.monday }
        let missing = week.first { $0.kind == .easy && $0.day < Self.today && $0.day > Self.monday }?.day
        let app = try await Self.app(plan, missing: missing)
        let days: [(String, Day?)] = [
            ("vo2", week.first { $0.kind == .vo2max }?.day), ("limiar", week.first { $0.kind == .threshold }?.day),
            ("rodagem", missing), ("longao", week.first { $0.kind == .long }?.day), ("folga", week.first { $0.kind == .off }?.day),
        ]
        for (name, day) in days {
            guard let day else { continue }
            for item in Self.sizes where name == "vo2" || item.name != "ipad-1590" {
                let screen = PlanHost(path: [.day(day.iso)])
                try await Self.render(
                    screen.environment(app).modelContainer(app.container), name: "\(name)-\(item.name)", dir: dir, size: item.size, sizeClass: item.sizeClass
                )
            }
        }
        if let group = app.trainer.weekGroups.first(where: { $0.start == Self.monday }) {
            let difficulty = app.trainer.weekDifficulty(group)
            let board = ScrollView {
                VStack(spacing: 0) {
                    ForEach(group.rows) { TrainerWeekLane(data: TrainerWeekBoardText.lane($0, runs: [], today: Self.today, difficulty: difficulty)) }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
            }
            .background(BrandColors.background)
            try await Self.render(board, name: "semana-iphone-440", dir: dir, size: CGSize(width: 440, height: 700), sizeClass: .compact)
        }
    }

    @Test func planOpensWithTheWorkoutOfTheDayBeside() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let app = try await Self.app(Self.plan(), missing: nil)
        for item in Self.sizes {
            try await Self.render(
                PlanHost(path: []).environment(app).modelContainer(app.container), name: "plano-\(item.name)", dir: dir, size: item.size, sizeClass: item.sizeClass
            )
        }
    }

    @Test func doneWorkoutKeepsTheSwitchBesideTheDate() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let app = try await Self.app(Self.plan(), missing: nil, ranToday: true)
        for item in Self.sizes where item.name == "ipad-1366" || item.name == "ipad-1270" {
            try await Self.render(
                PlanHost(path: []).environment(app).modelContainer(app.container), name: "feito-\(item.name)", dir: dir, size: item.size, sizeClass: item.sizeClass
            )
        }
    }

    @Test func hillsExplainTheLowLoad() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        var plan = Self.plan()
        let index = try #require(plan.workouts.firstIndex { $0.kind == .vo2max })
        var hills = try #require(Self.plan(hills: true).workouts.first { $0.variant == .hills })
        hills.day = plan.workouts[index].day
        plan.workouts[index] = hills
        let day = plan.workouts[index].day
        let app = try await Self.app(plan, missing: nil)
        for item in Self.sizes {
            try await Self.render(
                PlanHost(path: [.day(day.iso)]).environment(app).modelContainer(app.container), name: "subida-\(item.name)", dir: dir, size: item.size,
                sizeClass: item.sizeClass
            )
        }
    }

    static func render(_ view: some View, name: String, dir: String, size: CGSize, sizeClass: UIUserInterfaceSizeClass, wait: Duration = .milliseconds(1_200)) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        for (style, suffix) in [(UIUserInterfaceStyle.dark, "escuro"), (.light, "claro")] {
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(origin: .zero, size: size)
            window.overrideUserInterfaceStyle = style
            window.traitOverrides.horizontalSizeClass = sizeClass
            window.rootViewController = UIHostingController(rootView: view)
            window.makeKeyAndVisible()
            try await Task.sleep(for: wait)
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            try image.pngData()?.write(to: URL(filePath: dir).appending(path: "\(name)-\(suffix).png"))
            window.isHidden = true
        }
    }
}

struct PlanHost: View {
    @State var path: [TrainerRoute]

    var body: some View { WorkoutsHubView(trainerPath: $path) }
}
