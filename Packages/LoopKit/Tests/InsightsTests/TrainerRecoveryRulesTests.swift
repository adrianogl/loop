import Foundation
@testable import Insights
import LoopCore
import Metrics
import Testing

@Suite struct TrainerRecoveryRulesTests {
    private let day = Day(iso: "2026-12-24")!
    private let paces = TrainerPaces(
        easy: 297, long: 297, threshold: 250, vo2max: 230, race: nil, marathon: 266, easyRuns: 5, thresholdRuns: 4, vo2Runs: 0
    )

    private func workout(_ blocks: [TrainerQualityBlock], closing: Bool, variant: TrainerVariant? = nil) -> TrainerWorkout {
        TrainerEngine.qualityWorkout(
            day: day, session: TrainerQualitySession(kind: .vo2max, method: .intervals, blocks: blocks, closing: closing, variant: variant),
            paces: paces, lowered: false, rationale: ""
        )
    }

    @Test func repetitionPaceIsFifteenSecondsFasterThanVo2() {
        let band = TrainerEngine.repetitionBand(paces)

        #expect(band.low == 212 && band.high == 218)
    }

    @Test func vo2With400MetersHasEightPointEightKilometersInUnderAnHour() throws {
        let vo2 = workout([TrainerQualityBlock(repeats: 12, meters: 400)], closing: true)
        let time = try #require(TrainerEngine.timeEstimate(vo2, fallback: nil))

        #expect(vo2.totalMeters == 8_800)
        #expect(vo2.steps.map(\.meters) == [3_000, 100, 0, 400, 0, 0, 200, 0])
        #expect(vo2.steps.map(\.restSeconds) == [nil, nil, 60, nil, 60, 60, nil, 90])
        #expect(vo2.steps.map(\.isMovingPause) == [false, false, true, false, false, false, false, true])
        #expect((3_300...3_360).contains(time.fastest))
        #expect((3_360...3_420).contains(time.slowest))
    }

    @Test(arguments: [(300.0, 135.0), (400.0, 180.0)])
    func shortRepsPauseForAboutTwiceTheRep(meters: Double, seconds: Double) throws {
        let short = workout([TrainerQualityBlock(repeats: 8, meters: meters)], closing: false, variant: .shortReps)
        let pause = try #require(short.steps.last)

        #expect(short.totalMeters == 3_000 + 8 * meters)
        #expect(short.steps[1].paceLow == 212 && short.steps[1].paceHigh == 218)
        #expect(pause.isMovingPause && pause.meters == 0 && pause.repeats == 7 && pause.restSeconds == seconds)
    }

    @Test func loweredShortRepsKeepThePauseAndSayThereAreFewerReps() {
        let session = TrainerQualitySession(
            kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: 6, meters: 400)], closing: false, variant: .shortReps
        )

        #expect(TrainerEngine.restSeconds(session: session, block: session.blocks[0], paces: paces, lowered: true) == 180)
    }

    @Test func hillsKeepTheDistanceOnTheWayDown() throws {
        let hills = workout([TrainerQualityBlock(repeats: 8, meters: 200)], closing: false, variant: .hills)
        let back = try #require(hills.steps.last)

        #expect(hills.totalMeters == 3_000 + 1_600 + 1_600)
        #expect(back.meters == 200 && back.restSeconds == nil && back.paceLow == nil)
        #expect(TrainerEngineText.vo2FormatReason(.hills).contains("Desça trotando leve ou andando"))
        #expect(TrainerEngineText.cycleHillsReason.contains("Desça trotando leve ou andando"))
    }

    @Test func editingAVo2ReadsTheRestOfTheMainSeries() throws {
        let vo2 = workout([TrainerQualityBlock(repeats: 5, meters: 1_000)], closing: true)
        let draft = try #require(TrainerEngine.draft(of: vo2))

        #expect(draft.restSeconds == 150)
        #expect(TrainerEngine.applying(draft, to: vo2).steps == vo2.steps)
    }

    @Test func editingShortRepsDoesNotRepeatThePause() throws {
        let short = workout([TrainerQualityBlock(repeats: 8, meters: 400)], closing: false, variant: .shortReps)
        let draft = try #require(TrainerEngine.draft(of: short))
        let edited = TrainerEngine.applying(draft, to: short)

        #expect(edited.steps.count == 3)
        #expect(edited.totalMeters == short.totalMeters)
        #expect(draft.restSeconds == 180)
    }

    @Test func describeUsesTheMainPause() {
        let vo2 = workout([TrainerQualityBlock(repeats: 12, meters: 400)], closing: true)
        let short = workout([TrainerQualityBlock(repeats: 8, meters: 400)], closing: false, variant: .shortReps)

        #expect(TrainerEngine.describe(vo2).hasSuffix("parado 1:00"))
        #expect(TrainerEngine.describe(short).hasSuffix("pausa 3:00"))
    }

    @Test func savedPlansAreRefreshedWithTheNewRules() {
        #expect(TrainerEngineConstants.prescriptionRulesVersion == 10)
    }
}
