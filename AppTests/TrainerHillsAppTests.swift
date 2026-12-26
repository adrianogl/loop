import Foundation
import GarminAPI
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerHillsAppTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let monday = Day(iso: "2026-11-16")!

    private static func plan(_ focus: TrainerFocus, hills: Bool = true) -> TrainerPlan {
        let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)
        var form = TrainerCycleForm()
        form.choose(focus)
        return TrainerEngine.create(
            target: form.target(peakMeters: 80_000), structure: TrainerEngine.suggestedStructure(days), strength: [], history: TrainerHistory(runs: []),
            today: monday, now: .now, startMeters: 65_000, peakMeters: 80_000, paceOverrides: [.easy: 300, .long: 300, .threshold: 250], start: monday, hills: hills
        )
    }

    private static func write(_ view: some View, name: String) throws {
        for (suffix, scheme, width) in [("iphone-escuro", ColorScheme.dark, 430.0), ("iphone-claro", .light, 390.0)] {
            let renderer = ImageRenderer(content: view.padding(16).frame(width: width).background(BrandColors.background).environment(\.colorScheme, scheme))
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            guard let output else { continue }
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            try image.pngData()?.write(to: output.appending(path: "\(name)-\(suffix).png"))
        }
    }

    private static func stages(_ workout: TrainerWorkout) -> [TrainerStageRow] {
        TrainerStageText.rows(TrainerText.stepRows(workout), bands: [])
    }

    @Test func hillRunIsSentWithoutPaceOrHeartRateOnTheClimbs() throws {
        let run = try #require(Self.plan(.volume).workouts.first { $0.variant == .hillSprints })
        let steps = TrainerSendBuilder.runSteps(run, thresholdHeartRate: 170, maxHeartRate: 190)

        #expect(steps.count == 2)
        #expect(steps.last == .repeated(times: 6, steps: [.interval(meters: 100, fastest: nil, slowest: nil), .recovery(meters: 100)]))
    }

    @Test func hillDaysReadAsInTheApprovedMock() throws {
        let hills = try #require(Self.plan(.performance).workouts.first { $0.variant == .hills })
        let run = try #require(Self.plan(.volume).workouts.first { $0.variant == .hillSprints })

        #expect(TrainerText.daySummary(hills) == "8 × 200 m em subida.")
        #expect(Self.stages(hills).last?.title == "8 × 200 m em subida")
        #expect(Self.stages(hills).last?.detail?.contains("esforço forte, sem pace · desça os 200 m trotando leve ou andando") == true)
        #expect(TrainerText.dayName(run) == "Rodagem com subidas")
        #expect(TrainerText.daySummary(run) == "6 × 100 m em subida.")
        #expect(Self.stages(run).last?.title == "6 × 100 m em subida")
        #expect(Self.stages(run).last?.detail == "solto e rápido, sem pace · 100 m de volta caminhando até recuperar")
        #expect(Self.stages(run).last?.valueDetail == nil)
        #expect(Self.stages(run).first?.title == "Rodagem leve, 8,9 km")
    }

    @Test func garminPlanNamesTheClimbsInsteadOfStrides() {
        let steps = [
            PlannedStep(kind: .active, meters: 8_900, target: .pace(fastest: 292, slowest: 308)),
            PlannedStep(kind: .other, repeats: 6, children: [PlannedStep(kind: .active, meters: 100), PlannedStep(kind: .recovery, meters: 100)]),
        ]
        #expect(TodayWorkoutLineText.lines(steps, zones: nil, workout: "Rodagem com subidas 10 km").last?.title == "6 × 100 m em subida")
        #expect(SessionKind(title: "Rodagem com subidas 10 km", steps: steps) == .easy)
        #expect(SessionKind(title: "Subidas 6 km", steps: []) == .intervals)
        #expect(TodayWorkoutLineText.lines(steps, zones: nil, workout: "Rodagem 10 km").last?.title == "Strides 6 × 100 m")
    }

    @Test func reviewAddsTheHillRunToTheWeek() {
        let weeks = TrainerPlanReviewBuilder.weeks(Self.plan(.volume))
        #expect(weeks[0].sessions.hasSuffix("\nRodagem com 6 × 100 m em subida"))
        #expect(!weeks[1].sessions.contains("subida"))
        #expect(!TrainerPlanReviewBuilder.weeks(Self.plan(.volume, hills: false))[0].sessions.contains("subida"))
        #expect(TrainerPlanReviewBuilder.weeks(Self.plan(.performance))[0].sessions.hasSuffix("Subidas 8 × 200 m"))
    }

    @Test func snapshots() throws {
        try Self.write(
            VStack(alignment: .leading, spacing: 20) {
                ForEach([TrainerFocus.performance, .volume, .maintenance, .comeback], id: \.self) { focus in
                    TrainerHillsCard(isOn: .constant(focus != .maintenance), focus: focus)
                }
                TrainerHillsCard(isOn: .constant(true), focus: nil)
            },
            name: "subidas-formulario"
        )
        try Self.write(TrainerPlanReviewContent(plan: Self.plan(.volume), today: Self.monday), name: "subidas-revisao-volume")
        for (focus, variant, name) in [(TrainerFocus.performance, TrainerVariant.hills, "subidas-dia-completo"), (.volume, .hillSprints, "subidas-dia-rodagem")] {
            let workout = try #require(Self.plan(focus).workouts.first { $0.variant == variant })
            try Self.write(
                VStack(alignment: .leading, spacing: 12) {
                    Text(workout.title).font(.title2.bold())
                    Text(TrainerText.daySummary(workout) ?? "")
                    TrainerShapeChart(bars: TrainerText.shapeBars(workout.steps, in: workout), height: TrainerStageConstants.chartHeight)
                    TrainerStageList(rows: Self.stages(workout))
                    Text(workout.rationale).font(.footnote)
                },
                name: name
            )
        }
    }
}
