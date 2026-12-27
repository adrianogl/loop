import FITReader
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
import UIKit
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct WorkoutRunPageSnapshotTests {
    private typealias F = DetailedNarrativeFixtures
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static let rests = (1 ... 7).map { WorkoutStop(number: $0, startMeters: 3_000 + Double($0) * 400, seconds: 60, reason: .plannedRest) }
    private static let difficulty = TrainerWorkoutDifficulty(
        planned: TrainerLoad(zoneMinutes: [0, 20, 10, 10, 10]), plannedScore: 5, ran: true, done: TrainerLoad(zoneMinutes: [0, 24, 10, 8, 6]), doneScore: 4
    )
    private static let goals = [WorkoutGoalEntry(
        id: "meta", title: "10 km em 40:00", status: "no ritmo", good: true, lines: [], summary: "tiros a 3:48, 12 s/km mais rápidos que o ritmo da meta"
    )]

    @Test func pagesRender() async throws {
        let cases: [(name: String, run: SyntheticRun, workout: String?, stops: [WorkoutStop])] = [
            ("vo2", F.twelve, "VO2 9 km", Self.rests), ("rodagem", WorkoutPageFixtures.easy, "Rodagem 10 km", []), ("longao", WorkoutPageFixtures.long, "Longão 16 km", [
                WorkoutStop(number: 1, startMeters: 8_020, seconds: 45, reason: .habitual),
            ]), ("limiar", WorkoutPageFixtures.threshold, "Limiar 9 km", Self.rests), ("livre", WorkoutPageFixtures.free, nil, []), ("alerta", WorkoutPageFixtures.missed, "VO2 9 km", Self.rests),
        ]
        for item in cases {
            for (device, width, height) in [("ipad-1192", 1_192.0, 1_500.0), ("ipad-1590", 1_590, 1_300), ("iphone", 440, 2_500)] {
                for scheme in [ColorScheme.light, .dark] {
                    try await capture("\(item.name)-\(device)-\(scheme == .dark ? "escuro" : "claro")", page(item.run, name: item.workout, stops: item.stops, width: width), width: width, height: height, scheme: scheme)
                }
            }
        }
        for (device, width, height) in [("ipad-1192", 1_192.0, 1_300.0), ("ipad-1590", 1_590, 1_200), ("iphone", 440, 2_100)] {
            for scheme in [ColorScheme.light, .dark] {
                try await capture("previsto-\(device)-\(scheme == .dark ? "escuro" : "claro")", comparedPage(width: width), width: width, height: height, scheme: scheme)
            }
        }
        for size in [DynamicTypeSize.xLarge, .accessibility3] {
            let table = try #require(try comparedTable().table)
            let section = PlanDoneSection(table: table).padding(BrandConstants.screenPadding).dynamicTypeSize(size)
            try await capture("previsto-tabela-\(size == .xLarge ? "grande" : "acessibilidade")", section, width: 375, height: size == .xLarge ? 700 : 2_000, scheme: .light)
        }
        for (part, offset) in [("1", 0.0), ("2", 2_600)] {
            let large = try page(F.twelve, name: "VO2 9 km", stops: Self.rests, width: 440).dynamicTypeSize(.accessibility3)
            try await capture("vo2-iphone-letra-grande-\(part)", large.frame(width: 440, height: 5_200, alignment: .top).offset(y: -offset), width: 440, height: 2_600, scheme: .light)
        }
    }

    @Test(arguments: [SummaryTopicSource.gemini, .app])
    func writtenTopicsRender(source: SummaryTopicSource) async throws {
        let record = F.record(F.twelve, name: "VO2 9 km")
        let defaults = GeminiFixtures.defaults()
        let app = try AppModel(
            container: F.container([record], readiness: 40), keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            geminiKeyStore: MemoryKeyStore(nil), remoteDefaults: defaults, remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false,
            appleWriter: AppleTextWriter(isAvailable: { false }, respond: { _, _ in nil })
        )
        let topics = WorkoutDetailModel(activityId: record.activityId, context: app.container.mainContext).topics(plannedMeters: 9_000).topics
        switch source {
        case .gemini:
            DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(summary: nil, blocks: [:], topics: [
                SummaryTopic(mark: .good, title: "Você segurou os 12 tiros.", detail: "O ritmo médio foi de 3:52/km, com pouca diferença do primeiro ao último."),
                SummaryTopic(mark: .standout, title: "O fim foi forte.", detail: "Os três de 200 m saíram a 3:42, 3:41 e 3:40/km."),
                SummaryTopic(mark: .attention, title: "A prontidão era baixa, 40.", detail: "Faça a próxima rodagem bem leve."),
            ]), for: record.activityId)
        case .apple, .app: break
        }
        let written = app.narratives.summary(record.activityId).topics(topics)
        #expect(written.contains { $0.source == source } && written.allSatisfy { $0.source == source || $0.source == .app })
        for (device, width, height) in [("ipad-1192", 1_192.0, 1_500.0), ("ipad-1590", 1_590, 1_300), ("iphone", 440, 2_500)] {
            for scheme in [ColorScheme.light, .dark] {
                try await capture(
                    "texto-\(source)-\(device)-\(scheme == .dark ? "escuro" : "claro")", page(F.twelve, name: "VO2 9 km", stops: Self.rests, width: width).environment(app),
                    width: width, height: height, scheme: scheme
                )
            }
        }
    }

    @Test func openedPartsRender() async throws {
        let sections = WorkoutSectionBuilderTests.sections(WorkoutPageFixtures.missed, name: "VO2")
        let bar = try #require(sections[2].efforts.last)
        let rows = [
            ScoreRowData(part: .execution, name: "Execução", points: 49, maximum: 50, pointsText: "49/50", reasonText: nil),
            ScoreRowData(part: .intent, name: "Intenção", points: 23, maximum: 25, pointsText: "23/25", reasonText: nil),
            ScoreRowData(part: .cost, name: "Custo", points: 23, maximum: 25, pointsText: "23/25", reasonText: "mais eficiente que nos treinos anteriores"),
        ]
        let blocks = buildBlocks(WorkoutPageFixtures.missed.structure, zones: SyntheticRun.zones)
        for (device, width) in [("ipad", 1_192.0), ("iphone", 440)] {
            let content = VStack(alignment: .leading, spacing: DSSpacing.s6) {
                ScoreSummaryCard(rows: rows, isWide: width > 680)
                WorkoutBarsChart(sections: sections, selection: bar.id)
                WorkoutBarsChart(sections: sections, metric: .heartRate, selection: bar.id)
                RouteStopsList(stops: Self.rests + [WorkoutStop(number: 8, startMeters: 6_500, seconds: 40, reason: .habitual)], showsRests: true)
                BlocksSection(blocks: blocks, sections: sections, showsTarget: true, workoutName: "VO2", expanded: [0], selection: bar.id)
            }
            .padding(BrandConstants.screenPadding)
            for scheme in [ColorScheme.light, .dark] {
                try await capture("abertos-\(device)-\(scheme == .dark ? "escuro" : "claro")", content, width: width, height: 2_300, scheme: scheme)
            }
        }
    }

    private func page(_ run: SyntheticRun, name: String?, stops: [WorkoutStop], width: CGFloat) throws -> some View {
        let record = F.record(run, name: name ?? "")
        if name == nil {
            record.workoutName = nil
            record.structureData = nil
        }
        record.fastestSplit_1000 = 238
        record.activityTrainingLoad = 219
        record.trainingEffectLabel = "VO2MAX"
        record.aerobicTrainingEffect = 3.6
        record.anaerobicTrainingEffect = 2.6
        record.zoneSeconds = [120, 1_200, 600, 500, 400]
        record.samplesData = try JSONEncoder().encode(run.samples.map { sample in
            var sample = sample
            let angle = (sample.distance ?? 0) / 1_000
            sample.lat = 10 + sin(angle) * 0.004
            sample.lon = 10 + cos(angle) * 0.004
            sample.altitude = 800 + sin(angle * 2) * 12
            return sample
        })
        record.averageHR = 150
        record.maxHR = 172
        record.elevationGain = 24
        let previous = F.record(run, name: name ?? "", id: F.garminId + 1, daysAgo: 7)
        let container = try F.container([record, previous], readiness: name?.hasPrefix("VO2") == true ? 40 : 70)
        let model = WorkoutDetailModel(activityId: record.activityId, context: container.mainContext)
        let summary = try #require(model.summary)
        let result = WorkoutRunPage(
            model: model, summary: summary, planned: name == nil ? nil : WorkoutFeedbackFixtures.planned(.vo2max, kilometers: 9), difficulty: name == nil ? nil : Self.difficulty,
            next: WorkoutFeedbackFixtures.planned(.easy, kilometers: 10), goalEntries: name == nil ? [] : Self.goals, stops: stops,
            planTable: try table(model, name: name, container: container), width: width - BrandConstants.screenPadding * 2
        )
        .padding(BrandConstants.screenPadding)
        return PageHolder(content: result, container: container)
    }

    private func table(_ model: WorkoutDetailModel, name: String?, container: ModelContainer) throws -> PlanDoneTable? {
        let planned: TrainerWorkout? = switch name {
        case "Rodagem 10 km": PlanDoneFixtures.easy
        case "Longão 16 km": PlanDoneFixtures.long
        default: nil
        }
        return planned.flatMap { PlanDoneLoader.table(model, plan: .trainer($0), easyBand: PlanDoneFixtures.easyBand, context: container.mainContext) }
    }

    private func comparedTable() throws -> (model: WorkoutDetailModel, table: PlanDoneTable?, container: ModelContainer) {
        let record = PlanDoneFixtures.record(PlanDoneFixtures.thresholdRun(), name: "Limiar 10 km")
        record.trainingEffectLabel = "LACTATE_THRESHOLD"
        record.fastestSplit_1000 = 251
        record.maxHR = 174
        record.elevationGain = 38
        let records = [record] + PlanDoneFixtures.similar("Limiar 9 km", PlanDoneFixtures.similarThresholds)
        let container = try F.container(records, readiness: 72, goals: [PlanDoneFixtures.goal()])
        let model = WorkoutDetailModel(activityId: record.activityId, context: container.mainContext)
        let table = PlanDoneLoader.table(model, plan: .trainer(PlanDoneFixtures.threshold), easyBand: PlanDoneFixtures.easyBand, context: container.mainContext)
        return (model, table, container)
    }

    private func comparedPage(width: CGFloat) throws -> some View {
        let compared = try comparedTable()
        let page = WorkoutRunPage(
            model: compared.model, summary: try #require(compared.model.summary), planned: PlanDoneFixtures.threshold, difficulty: Self.difficulty,
            next: WorkoutFeedbackFixtures.planned(.easy, kilometers: 10), goalEntries: Self.goals, planTable: try #require(compared.table), width: width - BrandConstants.screenPadding * 2
        )
        .padding(BrandConstants.screenPadding)
        return PageHolder(content: page, container: compared.container)
    }

    private func capture(_ name: String, _ content: some View, width: CGFloat, height: CGFloat, scheme: ColorScheme) async throws {
        let page = content.frame(width: width, height: height, alignment: .top).background(BrandColors.background).environment(\.colorScheme, scheme)
        let controller = UIHostingController(rootView: page)
        controller.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: width, height: height)
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(800))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
        window.isHidden = true
        if let output = Self.output, let data = image.pngData() { try data.write(to: output.appending(path: "feito-\(name).png")) }
    }
}

private struct PageHolder<Content: View>: View {
    let content: Content
    let container: Any

    var body: some View { NavigationStack { ScrollView { content }.background(BrandColors.background) } }
}
