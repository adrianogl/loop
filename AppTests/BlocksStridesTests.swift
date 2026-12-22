import FITReader
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct BlocksStridesTests {
    private static let strideTarget = StepTarget.speed(low: 1_000.0 / 226, high: 1_000.0 / 220)

    private static func stride(_ ordinal: Int, secondsPerKm: Double, status: BlockStatus) -> WorkoutBlock {
        WorkoutBlock(
            kind: .active, ordinal: ordinal, label: "Stride \(ordinal)",
            prescribed: PrescribedStep(index: 2, intensity: .active, duration: .distance(meters: 100), target: strideTarget),
            laps: [], seconds: secondsPerKm / 10, distance: 100, avgSpeed: 1_000 / secondsPerKm, avgHeartRate: 140,
            maxHeartRate: 150, dominantZone: 2, status: status, strides: true
        )
    }

    private static func walk(_ ordinal: Int) -> WorkoutBlock {
        WorkoutBlock(
            kind: .recovery, ordinal: ordinal, label: "Volta do stride \(ordinal)",
            prescribed: PrescribedStep(index: 3, intensity: .rest, duration: .time(seconds: 60), target: .open),
            laps: [], seconds: 60, distance: 60, avgSpeed: 1, avgHeartRate: 145,
            maxHeartRate: 150, dominantZone: 2, status: .noTarget, strides: true
        )
    }

    private static let main = WorkoutBlock(
        kind: .active, ordinal: 1, label: "Bloco 1",
        prescribed: PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 10_400), target: .speed(low: 1_000.0 / 310, high: 1_000.0 / 280)),
        laps: [], seconds: 10.4 * 294, distance: 10_400, avgSpeed: 10_400 / (10.4 * 294), avgHeartRate: 148,
        maxHeartRate: 158, dominantZone: 2, status: .inTarget
    )

    private static let stridePaces: [(Double, BlockStatus)] = [(224, .inTarget), (227, .slower), (219, .faster), (207, .faster), (212, .faster), (214, .faster)]

    private static let easyWithStrides: [WorkoutBlock] = [main] + stridePaces.enumerated().flatMap { index, item in
        [stride(index + 1, secondsPerKm: item.0, status: item.1), walk(index + 1)]
    }

    @Test func stridesAfterTheMainBlockGoToTheirOwnSection() {
        let noun = BlockNaming.workoutNoun(Self.easyWithStrides, workoutName: "Rodagem 10,4 km + 6 × 100 m")
        let sections = BlockNaming.sections(Self.easyWithStrides, noun: noun)

        #expect(sections.map(\.title) == ["Rodagem", "Strides no fim"])
        #expect(sections.map(\.stridesAtEnd) == [false, true])
        #expect(sections[1].positions == Array(1...12))
    }

    @Test func stridesBeforeTheRepeatsStayInTheWarmup() {
        let warmup = WorkoutBlock(kind: .warmup, ordinal: 1, label: "Aquecimento", prescribed: nil, laps: [], seconds: 900, distance: 3_000, avgSpeed: 3.3, avgHeartRate: 140, maxHeartRate: 150, dominantZone: 2, status: .noTarget)
        let repeats = (1...3).map { ordinal in
            WorkoutBlock(
                kind: .active, ordinal: ordinal, label: "Tiro \(ordinal)",
                prescribed: PrescribedStep(index: 5, intensity: .active, duration: .distance(meters: 1_000), target: Self.strideTarget),
                laps: [], seconds: 222, distance: 1_000, avgSpeed: 1_000 / 222, avgHeartRate: 170, maxHeartRate: 178, dominantZone: 4, status: .inTarget
            )
        }
        let blocks = [warmup, Self.stride(1, secondsPerKm: 224, status: .inTarget), Self.walk(1), Self.stride(2, secondsPerKm: 207, status: .faster), Self.walk(2)] + repeats

        let sections = BlockNaming.sections(blocks)

        #expect(sections.map(\.title) == ["Aquecimento", "Série · 3 × 1 km"])
        #expect(sections.allSatisfy { !$0.stridesAtEnd })
        #expect(StridesSummaryBuilder.status(blocks[3]) == .inTarget)
    }

    @Test func strideFasterThanTheRangeIsNotAnError() {
        let blocks = Self.easyWithStrides

        #expect(StridesSummaryBuilder.status(blocks[1]) == .inTarget)
        #expect(StridesSummaryBuilder.status(blocks[3]) == .slower)
        #expect(StridesSummaryBuilder.status(blocks[7]) == .inTarget)
        #expect(StridesSummaryBuilder.status(blocks[0]) == .inTarget)
    }

    @Test func stridesAtTheEndBecomeOneRow() throws {
        let blocks = Self.easyWithStrides
        let summary = try #require(StridesSummaryBuilder.summary(Array(1...12), blocks: blocks, bars: []))

        #expect(summary.title == "6 × 100 m")
        #expect(summary.target == "alvo 3:40–3:46")
        #expect(summary.paceText == "3:37")
        #expect(summary.status == .inTarget)
        #expect(summary.paces.map(\.pace) == ["3:44", "3:47", "3:39", "3:27", "3:32", "3:34"])
        #expect(summary.paces.map(\.ordinal) == ["1º", "2º", "3º", "4º", "5º", "6º"])
        #expect(summary.note == "Voltas de 1 min andando entre eles. Stride não tem alvo de FC, e mais rápido que a faixa não conta como erro.")
    }

    @Test func singleMainBlockUsesTheWorkoutName() {
        let noun = BlockNaming.workoutNoun(Self.easyWithStrides, workoutName: "Rodagem 10,4 km + 6 × 100 m")

        #expect(BlockNaming.tableLabel(Self.main, noun: noun).title == "Rodagem")
        #expect(BlockNaming.tableLabel(Self.main, noun: noun).detail == "10,4 km")
        #expect(BlockNaming.workoutNoun(Self.easyWithStrides, workoutName: "Longão 18 km")?.text == "longão")
        #expect(BlockNaming.workoutNoun(Self.easyWithStrides, workoutName: "Treino livre") == nil)
        #expect(BlockNaming.tableLabel(Self.main).title == "1º bloco")
        #expect(BlockNaming.workoutNoun([Self.main, Self.main], workoutName: "Rodagem") == nil)
    }

    @Test func lastPartialKilometerShowsItsDistance() {
        func kilometer(_ ordinal: Int, meters: Double) -> WorkoutBlock {
            WorkoutBlock(kind: .active, ordinal: ordinal, label: "Km \(ordinal)", prescribed: nil, laps: [], seconds: meters * 0.29, distance: meters, avgSpeed: 3.4, avgHeartRate: 148, maxHeartRate: 150, dominantZone: 2, status: .noTarget)
        }
        let rows = (1...10).map { kilometer($0, meters: 1_000) } + [kilometer(11, meters: 397)]

        #expect(BlockNaming.kilometerLabel(rows, index: 10) == "Últimos 400 m")
        #expect(BlockNaming.kilometerLabel(rows, index: 9) == nil)
        #expect(BlockNaming.kilometerLabel(Array(rows.prefix(10)), index: 9) == nil)

        let lateSplits = (1...10).map { kilometer($0, meters: 1_006) } + [kilometer(11, meters: 340)]
        #expect(BlockNaming.kilometerLabel(lateSplits, index: 10) == "Últimos 400 m")
    }

    @Test func analysisTextNamesTheEasyRunInKilometers() {
        let assessment = WorkoutAssessment(
            positives: [Finding(group: .positive, kind: .blockInTarget, blockOrdinal: nil, facts: [FindingFact.inTarget: 1, FindingFact.total: 1])],
            negatives: [],
            attention: [Finding(group: .attention, kind: .cardiacDrift, blockOrdinal: 0, facts: [FindingFact.fromHR: 144, FindingFact.toHR: 151, FindingFact.rise: 0.05])]
        )

        let summary = WorkoutFeedback.summary(assessment: assessment, blocks: Self.easyWithStrides, workoutName: "Rodagem 10,4 km + 6 × 100 m")

        #expect(summary.feedback.first == "Treino cumprido: a rodagem de 10,4 km saiu no alvo, com média de 4:54/km.")
        #expect(summary.entries.map(\.title).contains("Deriva cardíaca na rodagem"))
        #expect(summary.entries.map(\.title).contains("A rodagem de 10,4 km no alvo"))
        #expect(summary.feedback.contains { $0.hasPrefix("Para ajustar: deriva cardíaca na rodagem") })
    }

    @Test func analysisTextWithoutTheWorkoutNameUsesTheBlockInKilometers() {
        let assessment = WorkoutAssessment(
            positives: [Finding(group: .positive, kind: .blockInTarget, blockOrdinal: nil, facts: [FindingFact.inTarget: 1, FindingFact.total: 1])],
            negatives: [],
            attention: [Finding(group: .attention, kind: .cardiacDrift, blockOrdinal: 0, facts: [FindingFact.fromHR: 144, FindingFact.toHR: 151, FindingFact.rise: 0.05])]
        )

        let summary = WorkoutFeedback.summary(assessment: assessment, blocks: Self.easyWithStrides)

        #expect(summary.feedback.first == "Treino cumprido: o bloco de 10,4 km saiu no alvo, com média de 4:54/km.")
        #expect(summary.entries.map(\.title).contains("Primeiro bloco de 10,4 km com deriva cardíaca"))
    }

    @Test func targetShowsOnceForEachSequenceOfEqualBlocks() {
        func block(_ kind: BlockKind, _ target: StepTarget) -> WorkoutBlock {
            let step = PrescribedStep(index: 0, intensity: kind == .recovery ? .recovery : .active, duration: .distance(meters: 1_000), target: target)
            return WorkoutBlock(kind: kind, ordinal: 1, label: "Bloco", prescribed: step, laps: [], seconds: 240, distance: 1_000, avgSpeed: 4, avgHeartRate: nil, maxHeartRate: nil, dominantZone: nil, status: .inTarget)
        }
        let slow = StepTarget.speed(low: 1_000 / 258, high: 1_000 / 252)
        let fast = StepTarget.speed(low: 1_000 / 253, high: 1_000 / 247)
        let blocks = [block(.active, slow), block(.recovery, .open), block(.active, slow), block(.recovery, .open), block(.active, fast)]

        #expect(blocks.indices.map { BlockNaming.targetLabel(Array(blocks.indices), index: $0, blocks: blocks) } == ["alvo 4:12–4:18", nil, nil, nil, "alvo 4:07–4:13"])
    }
}
