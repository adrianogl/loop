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

    @Test func savedHillStepsSendOneDescentPerClimb() throws {
        let hills = TrainerWorkout(
            day: Self.monday, kind: .vo2max, title: "Subidas 6,2 km", totalMeters: 6_200, steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 292, paceHigh: 308),
                TrainerStep(kind: .work, repeats: 8, meters: 200, method: .intervals),
                TrainerStep(kind: .recovery, repeats: 7, meters: 200),
            ], rationale: "", method: .intervals, variant: .hills
        )
        let run = TrainerWorkout(
            day: Self.monday, kind: .easy, title: "Rodagem com subidas 10 km", totalMeters: 10_000, steps: [
                TrainerStep(kind: .steady, meters: 8_800, paceLow: 292, paceHigh: 308),
                TrainerStep(kind: .work, repeats: 6, meters: 100),
                TrainerStep(kind: .recovery, repeats: 5, meters: 100),
            ], paceLow: 292, paceHigh: 308, rationale: "", variant: .hillSprints
        )

        #expect(TrainerSendBuilder.runSteps(hills) == [
            .warmup(meters: 3_000, fastest: 292, slowest: 308),
            .repeated(times: 8, steps: [.interval(meters: 200, fastest: nil, slowest: nil), .recovery(meters: 200)]),
        ])
        #expect(TrainerSendBuilder.runSteps(run) == [
            .interval(meters: 8_800, fastest: 292, slowest: 308),
            .repeated(times: 6, steps: [.interval(meters: 100, fastest: nil, slowest: nil), .recovery(meters: 100)]),
        ])
    }

    @Test func generatedHillDaysKeepTheSavedFormatAndSendTheirWholeDistance() throws {
        for (focus, variant) in [(TrainerFocus.performance, TrainerVariant.hills), (.volume, .hillSprints)] {
            let workout = try #require(Self.plan(focus).workouts.first { $0.variant == variant })
            let work = try #require(workout.steps.first { $0.kind == .work })
            let descent = try #require(workout.steps.last)

            #expect(descent.kind == .recovery && descent.repeats == work.repeats - 1)
            #expect(Self.sentMeters(TrainerSendBuilder.runSteps(workout)) == workout.totalMeters)
        }
    }

    private static func sentMeters(_ steps: [PlannedRunStep]) -> Double {
        steps.reduce(0.0) { total, step in
            switch step {
            case .warmup(let meters, _, _, _), .cooldown(let meters, _, _, _), .interval(let meters, _, _, _): total + meters
            case .recovery(let meters, _, _): total + meters
            case .repeated(let times, let inner): total + Double(times) * sentMeters(inner)
            case .rest: total
            }
        }
    }

    @Test func hillDaysDrawEveryDescent() throws {
        for (focus, variant) in [(TrainerFocus.performance, TrainerVariant.hills), (.volume, .hillSprints)] {
            let workout = try #require(Self.plan(focus).workouts.first { $0.variant == variant })
            let work = try #require(workout.steps.first { $0.kind == .work })
            let bars = TrainerText.shapeBars(workout.steps, in: workout)

            #expect(bars.filter { $0.kind == .work }.count == work.repeats)
            #expect(bars.filter { $0.kind == .recovery }.count == work.repeats)
            #expect(bars.last?.kind == .recovery)
            #expect(bars.reduce(0.0) { $0 + $1.meters } == workout.totalMeters)
            #expect(TrainerText.stepRows(workout).count == 4)
        }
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
        #expect(Self.stages(run).first?.title == "Rodagem leve, 8,8 km")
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
