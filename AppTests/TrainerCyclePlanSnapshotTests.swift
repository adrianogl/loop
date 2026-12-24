import Foundation
import Insights
import LoopCore
import Storage
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerCyclePlanSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let today = Day(iso: "2026-11-12")!
    private static let monday = Day(iso: "2026-11-16")!

    private static func plan(_ form: TrainerCycleForm = TrainerCycleForm(), start: Day = monday) -> TrainerPlan {
        TrainerEngine.create(
            target: form.target(peakMeters: 85_000), structure: TrainerEngine.suggestedStructure(TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)),
            strength: [], history: TrainerHistory(runs: []), today: today, now: .now, startMeters: 72_000, peakMeters: 85_000,
            paceOverrides: [.easy: 303, .long: 300, .threshold: 250], start: start
        )
    }

    private static func write(_ view: some View, name: String) throws {
        for (suffix, scheme, width) in [("iphone-escuro", ColorScheme.dark, 430.0), ("ipad-claro", .light, 640.0)] {
            let renderer = ImageRenderer(content: view.padding(16).frame(width: width).background(BrandColors.background).environment(\.colorScheme, scheme))
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            guard let output else { continue }
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            try image.pngData()?.write(to: output.appending(path: "\(name)-\(suffix).png"))
        }
    }

    @Test func form() throws {
        var form = TrainerCycleForm()
        try Self.write(
            VStack(alignment: .leading, spacing: 16) {
                TrainerFocusCard(form: .constant(form))
                TrainerCycleLengthCard(form: .constant(form), minimumWeeks: 0)
                TrainerStartCard(
                    choice: .constant(.monday), date: .constant(.now), start: Self.monday, today: Self.today, cycleWeeks: 12, startsAfterTarget: false
                )
                TrainerProgressionCard(form: .constant(form), startMeters: 72_000, peakMeters: 85_000, runs: 6)
                TrainerFocusSummary(focus: .performance, weeks: 12)
            },
            name: "ciclo-formulario"
        )
        form.choose(.comeback)
        form.weeks = 12
        try Self.write(
            VStack(alignment: .leading, spacing: 16) {
                TrainerFocusCard(form: .constant(form))
                TrainerCycleLengthCard(form: .constant(form), minimumWeeks: 9)
                TrainerFocusSummary(focus: .comeback, weeks: 12)
            },
            name: "ciclo-formulario-retomada"
        )
    }

    @Test func review() throws {
        let plan = Self.plan()
        try Self.write(TrainerPlanReviewContent(plan: plan, today: Self.today), name: "ciclo-revisao")
        try Self.write(
            TrainerPlanDecision(
                start: Self.monday, today: Self.today, active: Self.plan(start: Self.today), activeWeek: 5, isWorking: false, onConfirm: {}, onBack: {}
            ),
            name: "ciclo-revisao-fim"
        )
    }

    @Test func planCard() throws {
        let plan = Self.plan()
        let cells = plan.ownWeeks.map { week in
            TrainerWeekCell(
                id: week.index, title: "", kilometers: "", detail: "", phase: week.phase, isCurrent: week.index == 5, isPast: week.index < 5, isRace: false,
                start: week.start, number: week.number, phaseTitle: TrainerText.phaseName(of: week)
            )
        }
        let today = Self.monday.adding(days: 30)
        try Self.write(TrainerCycleCard(plan: plan, cells: cells, week: plan.week(covering: today), today: today), name: "ciclo-cartao")
        try Self.write(TrainerCycleOutlookView(outlook: TrainerEngine.cycleOutlook(plan, today: today)), name: "ciclo-pagina")
    }

    @Test func pendingPlanAndRenewal() throws {
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            remoteDefaults: UserDefaults(suiteName: "TrainerCyclePlanSnapshotTests.\(UUID().uuidString)")!,
            trainerStore: TrainerStore(
                url: FileManager.default.temporaryDirectory.appending(path: "cycle-snapshot-\(UUID().uuidString).json"),
                defaults: UserDefaults(suiteName: "cycle-snapshot-\(UUID().uuidString)")!
            ),
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false
        )
        let today = app.trainer.currentDay
        var plan = Self.plan(start: today.isoWeekStart)
        plan.next = TrainerNextPlan(
            start: today.isoWeekStart.adding(days: 14), target: TrainerCycleForm().target(peakMeters: 85_000), structure: plan.structure, dayPreference: plan.dayPreference,
            startMeters: 72_000, peakMeters: 85_000
        )
        plan.cycleNumber = 2
        plan.cycleRecords = [TrainerCycleRecord(
            number: 1, focus: .performance, first: Self.monday.adding(days: -84), last: Self.monday.adding(days: -1), startMeters: 67_000, peakMeters: 80_000,
            doneShare: 0.94, verdict: .increase, reason: "Cumpriu 94% do volume do ciclo. O pico sobe de 80 km para 85 km."
        )]
        app.trainer.persist(plan)
        try Self.write(TrainerNextPlanSection().environment(app), name: "ciclo-plano-novo")
        try Self.write(TrainerRenewalSection().environment(app), name: "ciclo-renovacao")
    }
}
