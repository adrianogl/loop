import Foundation
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor @Suite(.serialized) struct TodayRaceScreenTests {
    private nonisolated static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0) }

    private static func app() throws -> AppModel {
        let container = try TrainingSchema.container(inMemory: true)
        let context = container.mainContext
        let today = Day.today()
        for week in 0..<8 {
            for (offset, kilometers) in [(1, 10.0), (3, 12), (5, 18)] {
                let day = today.adding(days: -7 * week - offset)
                let start = try #require(Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 7)))
                let record = ActivityRecord(
                    activityId: Int64(week * 10 + offset), typeKey: "running", name: "Corrida", start: start, distance: kilometers * 1_000,
                    duration: kilometers * 270
                )
                record.fastestSplit_5000 = 1_170
                context.insert(record)
            }
        }
        context.insert(RaceRecord(name: "Prova", day: today.adding(days: 97).iso, distance: 15_000, goalSeconds: 3_600, priority: .a))
        context.insert(RaceRecord(name: "Meia", day: today.adding(days: 167).iso, distance: 21_097.5, goalSeconds: nil, priority: .b))
        context.insert(GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400))
        try context.save()
        return try AppModel(
            container: container, keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil),
            watchTokenStore: MemoryKeyStore(nil), remoteDefaults: UserDefaults(suiteName: "TodayRaceScreenTests.\(UUID().uuidString)")!,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false
        )
    }

    private static func window(_ view: some View, size: CGSize, dark: Bool) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        let host = UIHostingController(rootView: view)
        window.rootViewController = host
        host.traitOverrides.horizontalSizeClass = size.width > 500 ? .regular : .compact
        window.makeKeyAndVisible()
        return window
    }

    private static func wait(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0..<100 {
            if condition() { return true }
            try await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    @Test func todayFollowsTheRaceWhileOpen() async throws {
        let app = try Self.app()
        let context = app.container.mainContext
        let race = try #require(try context.fetch(FetchDescriptor<RaceRecord>()).first { $0.name == "Prova" })
        RaceGoalsLoader.last = nil
        let window = try Self.window(TodayView(path: .constant([])).environment(app).modelContainer(app.container), size: CGSize(width: 440, height: 2_000), dark: false)
        defer { window.isHidden = true }
        #expect(try await Self.wait { RaceGoalsLoader.last?.race?.goal?.targetSeconds == 3_600 })

        race.goalSeconds = nil
        race.updatedAt = .now
        try context.save()
        #expect(try await Self.wait { RaceGoalsLoader.last?.race?.name == "Prova" && RaceGoalsLoader.last?.race?.goal == nil })

        let moved = Day.today().adding(days: 20)
        race.day = moved.iso
        race.updatedAt = .now
        try context.save()
        #expect(try await Self.wait { RaceGoalsLoader.last?.race?.day == moved })

        race.deletedAt = .now
        race.updatedAt = .now
        try context.save()
        #expect(try await Self.wait { RaceGoalsLoader.last?.race?.name == "Meia" })
    }

    @Test func goalsReloadWhenTheDayChanges() async throws {
        let app = try Self.app()
        let raceDay = Day.today().adding(days: 97)
        func section(_ today: Day) -> AnyView {
            AnyView(
                TodayGoalsSection(initial: RaceGoalsLoader.read(container: app.container, today: today), today: today)
                    .environment(app).modelContainer(app.container)
            )
        }
        RaceGoalsLoader.last = nil
        let window = try Self.window(section(raceDay), size: CGSize(width: 440, height: 900), dark: false)
        defer { window.isHidden = true }
        #expect(try await Self.wait { RaceGoalsLoader.last?.race?.name == "Prova" })

        try #require(window.rootViewController as? UIHostingController<AnyView>).rootView = section(raceDay.adding(days: 1))
        #expect(try await Self.wait { RaceGoalsLoader.last?.race?.name == "Meia" })
    }

    @Test(.enabled(if: output != nil), arguments: [("iphone", 440.0, 1_700.0), ("ipad-vertical", 1_032, 1_376), ("ipad-horizontal", 1_376, 1_032)])
    func screens(device: String, width: Double, height: Double) async throws {
        let app = try Self.app()
        let race = try #require(try app.container.mainContext.fetch(FetchDescriptor<RaceRecord>()).first { $0.name == "Prova" })
        let views: [(String, AnyView)] = [
            ("hoje", AnyView(TodayView(path: .constant([])))), ("provas", AnyView(RaceListView())),
            ("prova", AnyView(NavigationStack { NextRaceView(raceId: race.id) })),
        ]
        let size = CGSize(width: width, height: height)
        for (name, view) in views {
            let dark = device == "iphone"
            let window = try Self.window(view.environment(app).modelContainer(app.container), size: size, dark: dark)
            try await Task.sleep(for: .seconds(4))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                window.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
            }
            try image.pngData()?.write(to: #require(Self.output).appending(path: "tela-\(name)-\(device).png"))
            window.isHidden = true
        }
    }
}
