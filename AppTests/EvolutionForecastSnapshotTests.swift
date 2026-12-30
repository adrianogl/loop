import Foundation
import Insights
import Narrative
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

    private static let sizes: [(name: String, size: CGSize, sizeClass: UIUserInterfaceSizeClass)] = [
        ("iphone-440", CGSize(width: 440, height: 1_750), .compact),
        ("ipad-1192", CGSize(width: 1_192, height: 1_300), .regular),
        ("ipad-1270", CGSize(width: 1_270, height: 1_192), .regular),
        ("ipad-1590", CGSize(width: 1_590, height: 1_192), .regular),
    ]

    private static func page(_ model: EvolutionModel, anchor: UnitPoint = .top) -> some View {
        NavigationStack {
            ScrollView {
                EvolutionSummaryView(model: model, goals: [], plan: nil, board: nil, history: nil, challenge: nil, opensStrength: false, onChat: {})
                    .padding(BrandConstants.screenPadding)
            }
            .defaultScrollAnchor(anchor)
            .background(BrandColors.background)
        }
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
    func summaryWithoutCards() async throws {
        let dir = try #require(ProcessInfo.processInfo.environment["SNAPSHOT_DIR"])
        let model = try await Self.filledModel()
        for (name, size, sizeClass) in Self.sizes {
            try await TrainerPlannedDaySnapshotTests.render(Self.page(model), name: "evolucao-\(name)", dir: dir, size: size, sizeClass: sizeClass)
        }
        for (name, size, sizeClass) in [("iphone-440", CGSize(width: 440, height: 2_600), .compact), ("ipad-1192", CGSize(width: 1_192, height: 2_600), UIUserInterfaceSizeClass.regular)] {
            for (part, anchor) in [("topo", UnitPoint.top), ("fim", .bottom)] {
                let large = Self.page(model, anchor: anchor).environment(\.dynamicTypeSize, .accessibility3)
                try await TrainerPlannedDaySnapshotTests.render(large, name: "evolucao-\(name)-letra-grande-\(part)", dir: dir, size: size, sizeClass: sizeClass)
            }
        }
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
    func sameEffortPages() async throws {
        let dir = try #require(ProcessInfo.processInfo.environment["SNAPSHOT_DIR"])
        let container = try SameEffortFixtures.store(today: Self.today)
        for (topic, page) in [(SameEffortTopic.pace(.easy), "rodagem"), (.pace(.threshold), "limiar"), (.endurance, "longao")] {
            for (name, size, sizeClass) in Self.sizes {
                let model = SameEffortDetailModel(period: .sixMonths, planStart: nil, container: container, today: Self.today)
                let view = NavigationStack { SameEffortDetailView(topic: topic, model: model) }
                try await TrainerPlannedDaySnapshotTests.render(view, name: "mesma-fc-\(page)-\(name)", dir: dir, size: CGSize(width: size.width, height: 1_300), sizeClass: sizeClass)
            }
        }
    }

    private static func filledModel() async throws -> EvolutionModel {
        let container = try store()
        let base = EvolutionModel(container: container, today: today)
        await base.load()
        func indicator(_ kind: IndicatorKind, _ now: Double, _ delta: Double, _ trend: IndicatorTrend) -> Indicator {
            Indicator(kind: kind, today: now, delta: delta, goalGap: nil, trend: trend)
        }
        let indicators = [
            indicator(.racePrediction, 3_878, -51, .better), indicator(.vo2max, 56, 0.5, .better), indicator(.fitness, 120, -14, .worse),
            indicator(.zone2Pace, 300, -6, .better), indicator(.thresholdPace, 250, -1, .same), indicator(.monthlyVolume, 180, 20, .better),
        ]
        var cards = base.cardData
        for item in indicators where EvolutionSummaryConstants.gridIndicators.contains(item.kind) {
            let points = (0...180).map { step in
                (today.adding(days: step - 180), (item.today ?? 0) - (item.delta ?? 0) * Double(180 - step) / 180 + sin(Double(step) / 8) * abs(item.delta ?? 0) / 4)
            }
            let stats = MetricStats(current: item.today, average: item.today, minimum: nil, maximum: nil, change: item.delta)
            let series = MetricSeries(kind: item.kind.metric, points: points, trend: points, normalBand: nil, stats: stats, monthly: [], lastYear: [], reading: "")
            cards[item.kind.metric] = MetricCardData(kind: item.kind.metric, stats: stats, chart: MetricChartData.make(series: series, markers: [], today: today, compact: true))
        }
        let bars = [43, 67, 60, 51, 75, 42, 30].enumerated().map { EvolutionVolumeBar(start: today.weekStart.adding(days: 7 * ($0 - 6)), kilometers: Double($1)) }
        let summary = EvolutionVolumeSummary(recent: 45, bars: bars)
        let overview = EvolutionOverview(
            overall: OverallState(indicators: indicators, facts: OverallFacts(verdict: .better, improved: 4, worsened: 1, total: 6, goalGapSeconds: nil)),
            heatmap: base.heatmap, outlook: base.outlook, race: base.raceContext, markers: [], zoneWeeks: base.zoneWeeks, zoneShift: base.zoneShift,
            records: base.records, strengthDays: [], volume: EvolutionVolume(weekly: summary, monthly: summary), racePoints: base.racePoints, firstWeek: base.firstWeek ?? today,
            sameEffort: SameEffortFixtures.report(today: today)
        )
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let snapshots = ScreenSnapshotStore(directory: directory)
        await snapshots.write(EvolutionSnapshot(today: today, period: .sixMonths, overview: overview, cards: cards), for: .evolution)
        return try #require(await EvolutionModel.restored(container: container, snapshots: snapshots, planStart: nil))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
    func forecastPages() async throws {
        let dir = try #require(ProcessInfo.processInfo.environment["SNAPSHOT_DIR"])
        let container = try Self.store()
        let context = container.mainContext
        for offset in 0...400 {
            let day = Self.today.adding(days: -offset).iso
            let seconds = 2_500 + Double(offset) * 0.25 + 8 * sin(Double(offset) / 9)
            context.insert(GarminRacePredictionRecord(day: day, time5K: Int(seconds / 2.08), time10K: Int(seconds)))
        }
        try context.save()
        let model = EvolutionModel(container: container, today: Self.today)
        await model.load()
        var ten = model.forecastReference(meters: 10_000, goals: [])
        ten.target = 2_460
        for (name, size, sizeClass) in Self.sizes {
            try await TrainerPlannedDaySnapshotTests.render(
                Self.racePage(model, container: container), name: "pagina-15km-\(name)", dir: dir, size: CGSize(width: size.width, height: 1_192), sizeClass: sizeClass
            )
            try await TrainerPlannedDaySnapshotTests.render(
                Self.tenPage(ten, container: container), name: "pagina-10km-\(name)", dir: dir, size: CGSize(width: size.width, height: 1_600), sizeClass: sizeClass
            )
        }
        try await TrainerPlannedDaySnapshotTests.render(
            Self.racePage(model, container: container).environment(\.dynamicTypeSize, .accessibility3), name: "pagina-15km-letra-grande", dir: dir, size: CGSize(width: 440, height: 2_000), sizeClass: .compact
        )
        try await TrainerPlannedDaySnapshotTests.render(
            Self.tenPage(ten, container: container).environment(\.dynamicTypeSize, .accessibility3), name: "pagina-10km-letra-grande", dir: dir, size: CGSize(width: 440, height: 2_600), sizeClass: .compact
        )
        let removed = NavigationStack {
            RaceForecastView(model: RaceForecastModel(meters: 12_000, period: .oneYear, planStart: nil, container: container, today: Self.today), reference: model.forecastReference(meters: 12_000, goals: []))
        }
        try await TrainerPlannedDaySnapshotTests.render(removed, name: "pagina-prova-removida", dir: dir, size: CGSize(width: 440, height: 1_192), sizeClass: .compact)

        let detail = MetricDetailModel(kind: .prediction10k, period: .sixMonths, container: container, today: Self.today)
        await detail.load()
        let chart = try #require(detail.forecast)
        let touched = VStack(spacing: DSSpacing.s6) {
            ForEach([0, chart.loop.count / 2, chart.loop.count - 1], id: \.self) { index in
                EvolutionForecastChart(data: chart, reference: ten, selectedDate: chart.loop[index].date)
            }
        }
        .padding(BrandConstants.screenPadding)
        .background(BrandColors.background)
        try await TrainerPlannedDaySnapshotTests.render(touched, name: "toque-iphone-440", dir: dir, size: CGSize(width: 440, height: 1_120), sizeClass: .compact)
    }

    private static func racePage(_ model: EvolutionModel, container: ModelContainer) -> some View {
        NavigationStack {
            RaceForecastView(
                model: RaceForecastModel(meters: 15_000, period: .sixMonths, planStart: nil, container: container, today: today),
                reference: model.forecastReference(meters: 15_000, goals: [])
            )
        }
    }

    private static func tenPage(_ reference: ForecastReference, container: ModelContainer) -> some View {
        NavigationStack {
            MetricDetailView(model: MetricDetailModel(kind: .prediction10k, period: .sixMonths, container: container, today: today), reference: reference)
        }
    }
}
