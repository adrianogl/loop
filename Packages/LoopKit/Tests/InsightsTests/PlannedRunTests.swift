import GarminAPI
import LoopCore
import Testing
@testable import Insights

@Suite struct PlannedRunTests {
    private let paces = TrainerPaces(easy: 300, long: 300, threshold: 253, vo2max: 235, marathon: 270)
    private let easyPace = PlannedTarget.pace(fastest: 292, slowest: 306)
    private var bands: [TrainerZoneBand] { TrainerZones.bands(thresholdHeartRate: 170, paces: paces) }

    private func plan(_ title: String, _ steps: [PlannedStep], meters: Double? = 10_000, seconds: Double? = nil) -> PlannedWorkout {
        PlannedWorkout(id: 1, day: "2026-12-29", title: title, estimatedSeconds: seconds, estimatedMeters: meters, steps: steps)
    }

    private func series(_ count: Int, _ work: PlannedStep, _ pause: PlannedStep) -> [PlannedStep] {
        [
            PlannedStep(kind: .warmup, meters: 2_000, target: easyPace),
            PlannedStep(kind: .other, repeats: count, children: [work, pause]),
            PlannedStep(kind: .cooldown, meters: 2_000, target: easyPace),
        ]
    }

    private func threshold(_ title: String = "Limiar", pace: PlannedTarget? = .pace(fastest: 250, slowest: 256)) -> PlannedWorkout {
        plan(title, series(6, PlannedStep(kind: .active, meters: 1_000, target: pace), PlannedStep(kind: .rest, seconds: 120)))
    }

    private func read(_ plan: PlannedWorkout) -> PlannedRun { PlannedRunReader.read(plan, paces: paces, bands: bands) }

    private func reason(_ plan: PlannedWorkout, paces: TrainerPaces?) -> TrainerReason {
        PlannedRunReader.reason(for: PlannedRunReader.read(plan, paces: paces, bands: []), paces: paces)
    }

    @Test func thresholdSeriesExplainsPurposeFormatAndPace() {
        let run = read(threshold())
        let reason = reason(threshold(), paces: paces)

        #expect(run.kind == .threshold)
        #expect(run.blocks == [PlannedRunBlock(repeats: 6, meters: 1_000, seconds: nil)])
        #expect(run.mainMeters == 6_000)
        #expect(reason.purpose == "Subir o seu limiar, o ritmo forte que você consegue segurar por cerca de 15 km.")
        #expect(reason.format == "Blocos de 1 km com pausa parada somam 6 km no limiar sem perder o ritmo.")
        #expect(reason.pace == "Do seu treinador, no treino enviado pela Garmin. Fica dentro do seu limiar atual, 4:13.")
    }

    @Test func seriesWithoutKnownNameUsesTheZoneOfTheTarget() {
        #expect(read(threshold("Intervalado")).kind == .threshold)
        #expect(read(threshold("Intervalado", pace: .pace(fastest: 232, slowest: 238))).kind == .vo2max)
        #expect(read(threshold("Intervalado", pace: .pace(fastest: 266, slowest: 274))).kind == nil)
    }

    @Test func unknownWorkoutDoesNotInventThePurpose() {
        let plan = threshold("Intervalado", pace: nil)
        let reason = reason(plan, paces: paces)

        #expect(read(plan).kind == nil)
        #expect(reason.purpose == PlannedRunReasonText.unknownPurpose)
        #expect(reason.format == "Blocos de 1 km com pausa parada somam 6 km.")
        #expect(reason.pace == "O treino não traz ritmo.")
    }

    @Test func paceComparisonNeedsAKnownThreshold() {
        var guessed = paces
        guessed.thresholdSource = .fallback

        #expect(reason(threshold(), paces: nil).pace == PlannedRunReasonText.source)
        #expect(reason(threshold(), paces: guessed).pace == PlannedRunReasonText.source)
        #expect(reason(threshold(pace: .pace(fastest: 232, slowest: 238)), paces: paces).pace.hasSuffix("É mais rápido que o seu limiar atual, 4:13."))
        #expect(reason(threshold(pace: .pace(fastest: 266, slowest: 274)), paces: paces).pace.hasSuffix("É mais lento que o seu limiar atual, 4:13."))
    }

    @Test func heartRateTargetIsNotReportedAsPace() {
        #expect(reason(threshold(pace: .zone(4)), paces: paces).pace == PlannedRunReasonText.heartRateOnly)
    }

    @Test func continuousRunsAreReadByNameSizeAndZone() {
        let steady = PlannedStep(kind: .active, meters: 10_000, target: easyPace)
        let free = PlannedStep(kind: .active, meters: 10_000)

        #expect(read(plan("Corrida", [steady])).kind == .easy)
        #expect(read(plan("Corrida", [free])).kind == nil)
        #expect(read(plan("Rodagem", [free])).kind == .easy)
        #expect(read(plan("Corrida", [free], meters: 18_000)).kind == .long)
        #expect(read(plan("Prova 10 km", [free])).kind == .race)
        #expect(read(plan("Ritmo de prova", [free])).kind == nil)
    }

    @Test func separateBlocksWithPausesCountAsBlocks() {
        let pace = PlannedTarget.pace(fastest: 250, slowest: 256)
        let run = read(plan("Limiar", [
            PlannedStep(kind: .warmup, meters: 2_000), PlannedStep(kind: .active, meters: 3_000, target: pace), PlannedStep(kind: .rest, seconds: 120),
            PlannedStep(kind: .active, meters: 2_000, target: pace),
        ]))

        #expect(run.isBlocks)
        #expect(run.pause == .standing)
        #expect(run.mainMeters == 5_000)
        #expect(!read(plan("Rodagem", [PlannedStep(kind: .active, meters: 8_000, target: easyPace), PlannedStep(kind: .recovery, meters: 500)])).isBlocks)
    }

    @Test func stridesDoNotBecomeTheMainBlock() {
        let run = read(plan("Rodagem", [
            PlannedStep(kind: .active, meters: 9_400, target: easyPace),
            PlannedStep(kind: .other, repeats: 6, children: [PlannedStep(kind: .active, meters: 100), PlannedStep(kind: .rest, seconds: 60)]),
        ]))

        #expect(run.hasStrides)
        #expect(!run.isBlocks)
        #expect(run.mainMeters == 9_400)
    }

    @Test func timedBlocksSumMinutes() {
        let timed = plan("VO2", series(5, PlannedStep(kind: .active, seconds: 180, target: .zone(5)), PlannedStep(kind: .recovery, seconds: 90)))

        #expect(reason(timed, paces: paces).format == "Tiros de 3 min com pausa andando ou trotando somam 15 min em ritmo forte, com tempo para recuperar entre eles.")
    }

    @Test func loadUsesTheTrainerScale() throws {
        let load = try #require(TrainerDifficulty.planned(threshold(), paces: paces, bands: bands, fallback: nil))
        let twin = TrainerWorkout(day: Day(iso: "2026-12-29")!, kind: .threshold, title: "Limiar", totalMeters: 10_000, steps: [
            TrainerStep(kind: .warmup, meters: 2_000, paceLow: 292, paceHigh: 306),
            TrainerStep(kind: .work, repeats: 6, meters: 1_000, paceLow: 250, paceHigh: 256),
            TrainerStep(kind: .recovery, repeats: 6, meters: 0, restSeconds: 120),
            TrainerStep(kind: .cooldown, meters: 2_000, paceLow: 292, paceHigh: 306),
        ], rationale: "")

        let expected = try #require(TrainerDifficulty.plannedLoad(twin, fallback: nil))
        #expect(load.planned.zoneMinutes.map { ($0 * 10).rounded() } == expected.zoneMinutes.map { ($0 * 10).rounded() })
        #expect(load.plannedScore == TrainerDifficulty.workoutScore(expected.value))
        #expect(load.plannedIntensity == .hard)
        #expect(!load.ran)
    }

    @Test func loadIsMissingWhenTheWorkoutDoesNotSayTheEffort() {
        let fallback = PaceBand(fastest: 292, slowest: 306)
        let open = plan("Rodagem", [PlannedStep(kind: .warmup), PlannedStep(kind: .active, meters: 8_000, target: easyPace)])

        #expect(TrainerDifficulty.planned(threshold(pace: nil), paces: paces, bands: bands, fallback: fallback) == nil)
        #expect(TrainerDifficulty.planned(threshold(), paces: nil, bands: [], fallback: fallback) == nil)
        #expect(TrainerDifficulty.planned(open, paces: paces, bands: bands, fallback: fallback) == nil)
        #expect(TrainerDifficulty.planned(plan("Corrida", []), paces: paces, bands: bands, fallback: fallback) == nil)
    }
}
