import Foundation
@testable import Insights
import LoopCore
import Testing

@Suite struct TrainerReasonTests {
    private let day = Day(iso: "2026-12-24")!
    private let paces = TrainerPaces(easy: 297, long: 297, threshold: 250, vo2max: 230, marathon: 266)

    private func quality(
        _ kind: TrainerDayKind, _ method: TrainerMethod, _ blocks: [(Int, Double)], closing: Bool = false, variant: TrainerVariant? = nil
    ) -> TrainerWorkout {
        TrainerEngine.qualityWorkout(
            day: day,
            session: TrainerQualitySession(
                kind: kind, method: method, blocks: blocks.map { TrainerQualityBlock(repeats: $0.0, meters: $0.1) }, closing: closing, variant: variant
            ),
            paces: paces, lowered: false, rationale: "", targetPace: 255, raceMeters: 21_097.5
        )
    }

    private func week(_ index: Int = 5, long: Double = 20_000) -> TrainerWeek {
        TrainerWeek(
            index: index, start: day.isoWeekStart, phase: .specific, isRecovery: false, plannedMeters: 70_000, longMeters: long,
            thresholdFocus: "", vo2Focus: ""
        )
    }

    private func long(_ stimulus: TrainerLongStimulus) throws -> TrainerWorkout {
        let target = TrainerTarget(kind: .race, name: "Prova", distanceMeters: 21_097.5)
        return try #require(TrainerEngine.stimulusLong(day: day, week: week(), stimulus: stimulus, paces: paces, target: target, extras: [], note: nil))
    }

    private func samples() throws -> [(String, TrainerWorkout)] {
        let easy = TrainerEngine.easyWorkout(day: day, meters: 10_000, paces: paces, rationale: "")
        let continuous = TrainerEngine.steadyWorkout(
            day: day, kind: .long, meters: 20_000, pace: 297, band: 7, title: "Longão 20 km", rationale: ""
        )
        let blocks = try #require(TrainerEngine.longBlocksWorkout(
            day: day, week: week(), paces: paces, long: TrainerLongPlan(mode: .blocks, stage: 2)
        ))
        return [
            ("Rodagem", easy),
            ("Rodagem com strides", TrainerEngine.stridesWorkout(day: day, meters: 10_000, paces: paces, rationale: "")),
            ("Rodagem com subidas", TrainerEngine.hillRunWorkout(day: day, meters: 10_000, paces: paces, rationale: "")),
            ("Média-longa", TrainerEngine.mediumLongWorkout(day: day, meters: 14_000, week: week(), paces: paces)),
            ("Opcional", TrainerEngine.easyWorkout(day: day, kind: .optionalEasy, meters: 8_000, paces: paces, rationale: "")),
            ("Fartlek", TrainerEngine.fartlekWorkout(day: day, meters: 10_000, paces: paces)),
            ("Limiar em blocos", quality(.threshold, .cruiseIntervals, [(3, 3_000)])),
            ("Limiar fracionado", quality(.threshold, .cruiseIntervals, [(4, 2_000)])),
            ("Limiar em pirâmide", quality(.threshold, .cruiseIntervals, [(1, 3_000), (1, 2_000), (1, 1_000)])),
            ("Tempo contínuo", quality(.threshold, .tempo, [(1, 8_000)], variant: .continuousTempo)),
            ("Limiar progressivo", quality(.threshold, .cruiseIntervals, [(3, 2_000)], variant: .progressiveThreshold)),
            ("Ritmo de prova", quality(.threshold, .racePace, [(3, 4_000)])),
            ("Ritmo-alvo do ciclo", quality(.threshold, .racePace, [(8, 1_000)], variant: .referencePace)),
            ("VO2 400 m", quality(.vo2max, .intervals, [(12, 400)], closing: true)),
            ("VO2 800 m", quality(.vo2max, .intervals, [(6, 800)], closing: true)),
            ("VO2 1 km", quality(.vo2max, .intervals, [(5, 1_000)], closing: true)),
            ("VO2 1,5 km", quality(.vo2max, .intervals, [(4, 1_500)], closing: true)),
            ("VO2 em pirâmide", quality(.vo2max, .intervals, [(2, 1_500), (3, 1_000)], closing: true)),
            ("Tiros curtos", quality(.vo2max, .intervals, [(8, 400)], variant: .shortReps)),
            ("Subidas", quality(.vo2max, .intervals, [(8, 200)], variant: .hills)),
            ("Pace-alvo", quality(.vo2max, .goalPace, [(4, 2_000)])),
            ("Longão contínuo", continuous),
            ("Longão em blocos", blocks),
            ("Longão progressivo", try long(.progressive)),
            ("Longão com final forte", try long(.fastFinish)),
            ("Longão com ritmo de prova", try long(.racePace)),
            ("Prova", TrainerEngine.raceWorkout(day: day, target: TrainerTarget(kind: .race, name: "Prova", distanceMeters: 21_097.5), paces: paces)),
        ]
    }

    @Test func everyWorkoutHasTheThreeParts() throws {
        let reasons = try samples().map { ($0.0, try #require(TrainerEngine.reason(for: $0.1))) }

        for (name, reason) in reasons {
            for text in [reason.purpose, reason.format, reason.pace] {
                #expect(text.hasSuffix(".") && !text.contains("  ") && !text.contains("pace I") && !text.contains("pace R"), "\(name)")
            }
        }
        #expect(Set(reasons.map(\.1.format)).count == reasons.count)
    }

    @Test func restDayHasNoReason() {
        #expect(TrainerEngine.reason(for: TrainerEngine.offWorkout(day: day)) == nil)
    }

    @Test func vo2ReasonUsesTheNumbersOfTheWorkout() throws {
        let reason = try #require(TrainerEngine.reason(for: quality(.vo2max, .intervals, [(12, 400)], closing: true)))

        #expect(reason.format.hasPrefix("12 × 400 m somam 4,8 km"))
        #expect(reason.format.contains("1:00, parado, menos que o tiro"))
        #expect(reason.format.contains("com 1:30 parado entre eles."))
        #expect(!reason.format.contains("andando") && !reason.format.contains("trotando"))
        #expect(reason.pace.contains("15 s/km mais rápidos"))
    }

    @Test func shortRepsAndStridesRestStanding() throws {
        let short = try #require(TrainerEngine.reason(for: quality(.vo2max, .intervals, [(8, 400)], variant: .shortReps)))

        #expect(short.format.contains("A pausa parada de 3:00 é longa de propósito"))
        #expect(TrainerEngineReasonText.easyStridesFormat.contains("com 1:00 parado entre elas"))
        #expect(TrainerEngineText.shortRepsRule([TrainerQualityBlock(repeats: 8, meters: 400)], rest: 180).contains("com 3:00 parado entre eles"))
    }

    @Test func aPauseLongerThanTheRepIsNotCalledShort() throws {
        var workout = quality(.vo2max, .intervals, [(12, 400)], closing: true)
        let index = try #require(workout.steps.firstIndex { $0.kind == .recovery && $0.method == nil })
        workout.steps[index].restSeconds = 120
        let reason = try #require(TrainerEngine.reason(for: workout))

        #expect(reason.format.contains("A pausa é de 2:00, parado."))
    }

    @Test func aWorkoutSavedWithTheOldClosingDescribesItself() throws {
        var workout = quality(.vo2max, .intervals, [(5, 1_000)], closing: true)
        let closing = try #require(workout.steps.firstIndex { $0.kind == .work && $0.method == .repetition })
        workout.steps[closing].paceLow = 221
        workout.steps[closing + 1] = TrainerStep(kind: .recovery, repeats: 2, meters: 200)
        let reason = try #require(TrainerEngine.reason(for: workout))

        #expect(reason.format.hasSuffix("correr rápido e relaxado."))
        #expect(reason.pace.contains("6 s/km mais rápidos"))
    }

    @Test func manualPaceSaysWhoSetIt() throws {
        let reason = try #require(TrainerEngine.reason(for: quality(.threshold, .cruiseIntervals, [(3, 3_000)]), manualPaces: [.threshold]))

        #expect(reason.pace == "Você ajustou este ritmo à mão no plano.")
    }

    @Test func contextOfTheDayOpensTheFormat() throws {
        var workout = TrainerEngine.easyWorkout(day: day, meters: 6_000, paces: paces, rationale: "")
        workout.context = "Semana da prova."
        let decoded = try JSONDecoder().decode(TrainerWorkout.self, from: JSONEncoder().encode(workout))
        let reason = try #require(TrainerEngine.reason(for: decoded))

        #expect(decoded == workout)
        #expect(reason.format.hasPrefix("Semana da prova. "))
    }
}
