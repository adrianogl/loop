import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
import UIKit
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct EvolutionForecastSnapshotTests {
    private typealias F = WorkoutDetailFixtures
    private static let today = Day(iso: F.day(F.base))!
    private static let splits: [Int: Double] = [330: 1_262, 280: 1_248, 230: 1_255, 185: 1_240, 160: 1_231, 120: 1_236, 90: 1_228, 62: 1_219, 41: 1_222, 24: 1_212, 9: 1_206]
    private static let results: [(daysAgo: Int, meters: Double, seconds: Double)] = [(300, 21_097.5, 5_640), (150, 42_195, 12_240), (75, 10_000, 2_560)]

    private static func store() throws -> ModelContainer {
        let container = try TrainingSchema.container(inMemory: true)
        let context = container.mainContext
        for (index, item) in splits.sorted(by: { $0.key > $1.key }).enumerated() {
            let run = F.run(id: Int64(index + 1), daysAgo: Double(item.key), meters: 9_200 + Double(index) * 300)
            run.fastestSplit_5000 = item.value
            run.bestEffortsData = try JSONEncoder().encode([RunEffort(meters: 5_000, seconds: item.value, source: .segment)])
            context.insert(run)
        }
        for (index, item) in results.enumerated() {
            let run = F.run(id: Int64(100 + index), daysAgo: Double(item.daysAgo), meters: item.meters)
            run.duration = item.seconds
            run.bestEffortsData = try JSONEncoder().encode([RunEffort(meters: item.meters, seconds: item.seconds, source: .segment)])
            context.insert(run)
            let race = RaceRecord(name: "Prova \(index + 1)", day: today.adding(days: -item.daysAgo).iso, distance: item.meters, goalSeconds: nil, priority: .b)
            race.resultActivityId = run.activityId
            context.insert(race)
        }
        context.insert(RaceRecord(name: "Alvo", day: today.adding(days: 99).iso, distance: 15_000, goalSeconds: 3_870, priority: .a))
        try context.save()
        return container
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
    func forecastCards() async throws {
        let dir = try #require(ProcessInfo.processInfo.environment["SNAPSHOT_DIR"])
        let container = try Self.store()
        for (period, suffix) in [(EvolutionConstants.defaultPeriod, "6meses"), (.oneYear, "1ano")] {
            let model = EvolutionModel(container: container, today: Self.today, period: period)
            await model.load()
            let page = ScrollView {
                EvolutionSummaryView(model: model, goals: [], plan: nil, board: nil, history: nil, challenge: nil, opensStrength: false, onChat: {})
                    .padding(BrandConstants.screenPadding)
            }
            .background(BrandColors.background)
            try await TrainerPlannedDaySnapshotTests.render(page, name: "iphone-440-\(suffix)", dir: dir, size: CGSize(width: 440, height: 1_300), sizeClass: .compact)
            try await TrainerPlannedDaySnapshotTests.render(page, name: "ipad-1192-\(suffix)", dir: dir, size: CGSize(width: 1_192, height: 1_300), sizeClass: .regular)
            try await TrainerPlannedDaySnapshotTests.render(page, name: "ipad-1590-\(suffix)", dir: dir, size: CGSize(width: 1_590, height: 1_192), sizeClass: .regular)
            guard period == EvolutionConstants.defaultPeriod else { continue }
            let distance = try #require(model.distances(goals: []).first)
            let touched = VStack(spacing: DSSpacing.s6) {
                ForEach([0, distance.points.count / 2, distance.points.count - 1], id: \.self) { index in
                    EvolutionForecastChart(distance: distance, selectedIndex: index) { _ in }
                }
            }
            .padding(BrandConstants.screenPadding)
            .background(BrandColors.background)
            for (device, width) in [("iphone-440", 440.0), ("ipad-1192", 556), ("ipad-1590", 755)] {
                try await TrainerPlannedDaySnapshotTests.render(
                    touched, name: "toque-\(device)", dir: dir, size: CGSize(width: width, height: 1_120), sizeClass: .compact
                )
            }
            let large = page.environment(\.dynamicTypeSize, .accessibility3)
            try await TrainerPlannedDaySnapshotTests.render(large, name: "iphone-440-letra-grande", dir: dir, size: CGSize(width: 440, height: 2_400), sizeClass: .compact)
            let half = ScrollView {
                EvolutionForecastView(distances: Array(model.distances(goals: []).suffix(3)), period: period).padding(BrandConstants.screenPadding)
            }
            .background(BrandColors.background)
            try await TrainerPlannedDaySnapshotTests.render(half, name: "iphone-440-tres-cards", dir: dir, size: CGSize(width: 440, height: 800), sizeClass: .compact)
        }
    }
}
