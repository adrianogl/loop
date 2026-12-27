import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct ExplanationTests {
    private typealias F = WorkoutDetailFixtures
    private static let today = Day(iso: F.day(F.base))!

    @Test func everyMetricHasAnExplanation() {
        for kind in MetricKind.allCases {
            let items = MetricDetailText.explanation(kind)
            #expect(items.count == 2 && items.allSatisfy { !$0.text.isEmpty }, "\(kind)")
        }
    }

    @Test func groundContactHasNoVerdict() throws {
        let stats = MetricStats(current: 240, average: 245, minimum: 230, maximum: 260, change: -10)
        #expect(try #require(EvolutionText.change(kind: .groundContact, stats: stats)).trend == .unknown)
    }

    @Test func trainingEffectExplainsOnlyTheRowsOnTheTable() {
        let row = PlanDoneRow(kind: .load, title: PlanDoneConstants.load, planned: nil, done: "180", word: nil)
        #expect(PlanDoneText.explanation(PlanDoneTable(rows: [row])).map(\.title) == [PlanDoneConstants.load])
        #expect(PlanDoneText.explanation(PlanDoneTable(rows: [])).isEmpty)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
    func screens() async throws {
        let dir = try #require(ProcessInfo.processInfo.environment["SNAPSHOT_DIR"])
        let container = try TrainingSchema.container(inMemory: true)
        for index in 0..<90 {
            let run = F.run(id: Int64(index + 1), daysAgo: Double(index * 2), meters: 10_000)
            run.averageRunningCadenceInStepsPerMinute = 166 + Double((index * 7) % 11) - Double(index) / 20
            container.mainContext.insert(run)
        }
        try container.mainContext.save()
        let sizes: [(String, CGSize, UIUserInterfaceSizeClass)] = [
            ("iphone-440", CGSize(width: 440, height: 1_000), .compact), ("ipad-1192", CGSize(width: 1_192, height: 1_000), .regular),
            ("ipad-1590", CGSize(width: 1_590, height: 1_000), .regular),
        ]
        for (device, size, sizeClass) in sizes {
            let model = MetricDetailModel(kind: .cadence, period: .sixMonths, container: container, today: Self.today)
            try await TrainerPlannedDaySnapshotTests.render(
                NavigationStack { MetricDetailView(model: model) }, name: "explica-cadencia-\(device)", dir: dir, size: size, sizeClass: sizeClass
            )
            let open = ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s6) {
                    DSExplainedTitle(ExplanationConstants.readinessTitle, items: ExplanationConstants.readiness, isOpen: true)
                    TrainerWeekLoadBlock(
                        data: TrainerWeekLoadData(score: 7, average: 6, planned: 7, kilometers: "11,3", plannedKilometers: "72,6"), isExplained: true
                    )
                    EvolutionSectionLink(title: EvolutionZonesConstants.title, route: .running, explanation: ExplanationConstants.zones, isExplained: true)
                    EvolutionSectionLink(title: EvolutionZonesConstants.title, route: .running, explanation: ExplanationConstants.zones)
                    DSExplainedTitle(ExplanationConstants.runningFormTitle, items: ExplanationConstants.runningForm, style: .caption, isOpen: true)
                }
                .padding(BrandConstants.screenPadding)
            }
            .background(BrandColors.background)
            try await TrainerPlannedDaySnapshotTests.render(NavigationStack { open }, name: "explica-aberto-\(device)", dir: dir, size: size, sizeClass: sizeClass)
        }
    }
}
