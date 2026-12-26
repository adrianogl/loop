import SwiftUI
import Storage
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct DetailedAnalysisSnapshotTests {
    private typealias F = DetailedNarrativeFixtures
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static let repeats = DetailedNarrative(
        summary: "Você completou o treino com 7 dos 8 tiros de 400 m no alvo e nota 90. A FC média ficou 6 bpm mais baixa que no treino parecido de 7 dias antes, no mesmo pace. Isso pode indicar adaptação ao treino ou variação do dia.",
        blocks: [
            "1": "Você rodou 3 km a 5:00/km, com FC média de 140, e fechou com 4 strides de 100 m. O bloco serviu para preparar os tiros.",
            "2": "Você abriu a 3:46/km, um pouco acima do ritmo pedido. O quarto tiro caiu para 3:59/km e teve a recuperação mais longa, de 1:30. Depois o ritmo voltou para o alvo e fechou a 3:48/km.",
        ]
    )
    private static let long = DetailedNarrative(
        summary: "Você completou 16,0 km a 4:52/km, com o trecho mais lento no km 15, que subiu 30 m e saiu a 5:10/km.\n\nA FC foi de 130 no primeiro km para 150 no último, com o ritmo estável entre o km 5 e o km 14. A subida pode explicar os 152 bpm do km 15.",
        blocks: [:]
    )

    private func page(_ records: [ActivityRecord], _ narrative: DetailedNarrative?, _ status: DetailedNarrativeStatus = .app) throws -> (DetailedAnalysisModel, some View) {
        let container = try F.container(records)
        let model = DetailedAnalysisModel(activityId: records[0].activityId, goalEntries: [], plannedMeters: nil, context: container.mainContext)
        #expect(model.analysis != nil)
        return (model, DetailedAnalysisContent(model: model, narrative: narrative, status: status))
    }

    @Test func pagesRender() async throws {
        func repeatRuns() -> [ActivityRecord] { [F.record(F.repeats(), name: "VO2 8x400"), F.record(F.repeats(heartRate: 166), name: "VO2 8x400", id: F.garminId + 1, daysAgo: 7)] }
        func longRuns() -> [ActivityRecord] { [
            F.record(F.long, name: "Longão 16 km", climbingKm: 15),
            F.record(F.continuous(Array(repeating: 296, count: 14), heartRates: Array(repeating: 148, count: 14)), name: "Longão 14 km", id: F.garminId + 1, daysAgo: 7),
        ] }
        func easyRuns() -> [ActivityRecord] { [F.record(F.easy, name: "Rodagem 10 km")] }
        try await capture("blocos-gemini", try page(repeatRuns(), Self.repeats).1, height: 2_300)
        try await capture("blocos-app", try page(repeatRuns(), nil).1, height: 2_300)
        try await capture("blocos-espera", try page(repeatRuns(), nil, .writing).1, height: 2_300)
        try await capture("rodagem-limite", try page(easyRuns(), nil, .limit).1, height: 1_100)
        try await capture("rodagem-espera", try page(easyRuns(), nil, .writing).1, height: 1_100)
        try await capture("longao-gemini", try page(longRuns(), Self.long).1, height: 2_000)
        let spending: [(String, NarrativeSpendingState)] = [
            ("gasto-normal", .loaded(NarrativeSpendingTests.normal)), ("gasto-limite", .loaded(NarrativeSpendingTests.reached)), ("gasto-erro", .failed),
            ("gasto-credito-normal", .loaded(NarrativeSpendingTests.credited)), ("gasto-credito-acabando", .loaded(NarrativeSpendingTests.creditLow)),
            ("gasto-credito-e-limite", .loaded(NarrativeSpendingTests.bothWarnings)),
        ]
        for (name, state) in spending {
            let page = VStack(alignment: .leading, spacing: DSSpacing.s4) {
                NarrativeSettingsContent(isOn: .constant(true))
                NarrativeSpendingContent(state: state, today: NarrativeSpendingTests.today) {}
            }
            try await capture(name, page.frame(maxWidth: BrandConstants.readableWidth).frame(maxWidth: .infinity), height: 1_400)
        }
        let large = NarrativeSpendingContent(state: .loaded(NarrativeSpendingTests.bothWarnings), today: NarrativeSpendingTests.today) {}
        try await capture("gasto-credito-letra-grande", large.dynamicTypeSize(.accessibility5), height: 2_700)
        try await capture("ajustes", NarrativeSettingsContent(isOn: .constant(false)).frame(maxWidth: BrandConstants.readableWidth).frame(maxWidth: .infinity), height: 760)
    }

    @Test func appTextPagesRender() async throws {
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        func week() -> [ActivityRecord] {
            [(12, 2), (10, 4), (40, 12), (40, 20)].map { F.steady(kilometers: $0.0, id: F.garminId + 600 + Int64($0.1), daysAgo: $0.1) }
        }
        let repeats = [F.record(F.twelve, name: "VO2 12x400", id: F.garminId + 640), F.record(F.thresholds(), name: "Tiros 3x2km", id: F.garminId + 641, daysAgo: 9)] + week()
        let long = [F.record(F.long, name: "Longão 16 km", id: F.garminId + 642, climbingKm: 15), F.steady(kilometers: 14, id: F.garminId + 643, daysAgo: 7, name: "Longão 14 km")] + week()
        for (name, records) in [("tiros", repeats), ("longao", long)] {
            let container = try F.container(records, goals: [GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)])
            let blocks = DetailedNarrativeSource.load(activityId: records[0].activityId, container: container, watch: .garmin)?.workoutBlocks ?? []
            let entries = WorkoutGoalCheck.entries(record: records[0], runs: records, blocks: blocks, goals: [goal])
            let model = DetailedAnalysisModel(activityId: records[0].activityId, goalEntries: entries, plannedMeters: nil, context: container.mainContext)
            #expect(model.analysis?.finding(.weekLoad) != nil)
            try await capture(name, DetailedAnalysisContent(model: model, narrative: nil, status: .app), height: 2_600)
        }
    }

    private func capture(_ name: String, _ view: some View, height: CGFloat) async throws {
        guard let output = Self.output else { return }
        for (device, width) in [("iphone", 440.0), ("ipad", 1_032)] {
            for scheme in [ColorScheme.light, .dark] {
                let content = view
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.vertical, DSSpacing.s4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(BrandColors.background)
                    .environment(\.colorScheme, scheme)
                    .environment(\.horizontalSizeClass, device == "ipad" ? .regular : .compact)
                    .ignoresSafeArea()
                let host = UIHostingController(rootView: content)
                host.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
                let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
                let window = UIWindow(windowScene: scene)
                window.overrideUserInterfaceStyle = host.overrideUserInterfaceStyle
                window.frame = CGRect(x: 0, y: 0, width: width, height: height)
                window.rootViewController = host
                window.makeKeyAndVisible()
                try await Task.sleep(for: .milliseconds(500))
                let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
                try image.pngData()?.write(to: output.appending(path: "\(name)-\(device)-\(scheme == .dark ? "escuro" : "claro").png"))
                window.isHidden = true
            }
        }
    }
}
