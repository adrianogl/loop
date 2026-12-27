import LoopCore
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct WorkoutChartTextTests {
    private typealias F = StretchDetailFixtures

    private static func result(_ run: SyntheticRun, _ name: String?) -> WorkoutChartResult? {
        WorkoutChartText.result(WorkoutSectionBuilderTests.sections(run, name: name))
    }

    @Test func saysWhichKilometerWasOffTarget() {
        #expect(Self.result(F.easy, "Rodagem 10 km") == WorkoutChartResult(
            lead: "9 de 10 km no alvo.", rest: "O km 2 saiu 6 s mais lento. A FC foi de 140 no km 1 a 149 no km 10."
        ))
    }

    @Test func saysWhichRepeatsWereOffTarget() {
        #expect(Self.result(F.threshold, "Limiar 10 km") == WorkoutChartResult(
            lead: "4 de 6 tiros no alvo.", rest: "O 4º saiu 10 s mais rápido e o 6º, 4 s mais lento. A FC começou e terminou em 163."
        ))
    }

    @Test func countsWhenThereAreManyOffTarget() {
        let result = Self.result(WorkoutPageFixtures.long, "Longão 16 km")
        #expect(result?.lead == "12 de 16 km no alvo.")
        #expect(result?.rest.hasPrefix("1 saiu mais rápido e 3 saíram mais lentos.") == true)
    }

    @Test func allOnTargetAndWithoutTarget() {
        #expect(Self.result(WorkoutPageFixtures.easy, "Rodagem 10 km")?.lead == "Os 10 km ficaram no alvo.")
        #expect(Self.result(WorkoutPageFixtures.free, nil)?.lead == "Ritmo médio de 5:22/km.")
    }

    @Test func eachPartKeepsItsOwnTarget() throws {
        let threshold = try #require(WorkoutChartText.mains(WorkoutSectionBuilderTests.sections(F.threshold, name: "Limiar")).first)
        #expect(WorkoutChartText.labels(threshold, easyHeartRate: nil).target == "alvo dos tiros 4:10–4:16")
        let twelve = WorkoutSectionBuilderTests.sections(DetailedNarrativeFixtures.twelve, name: "VO2")
        #expect(WorkoutChartText.mains(twelve).map { WorkoutChartText.partLabels($0, metric: .pace).last } == ["3:50–3:56", "3:40–3:46"])
        let parts = WorkoutChartLayout(WorkoutSectionBuilder.groups(twelve), strides: [], width: 370).parts(twelve, width: 370)
        #expect(parts.map(\.section.title) == ["12 × 400 m", "3 × 200 m"])
        #expect(parts.first?.x == 0 && abs((parts.last.map { $0.x + $0.width } ?? 0) - 370) < 0.001)
    }

    @Test func strongFinishCountsBothParts() {
        #expect(Self.result(F.strongFinish, "Longão 10 km") == WorkoutChartResult(
            lead: "6 de 10 km no alvo.", rest: "Na 2ª parte (4 km), 4 saíram mais lentos. A FC foi de 140 na 1ª parte a 160 na última."
        ))
    }

    @Test func progressiveThresholdNamesEachBlock() {
        #expect(Self.result(F.progressive, "Limiar 9 km") == WorkoutChartResult(
            lead: "1 de 3 blocos no alvo.", rest: "O 2º bloco saiu 10 s mais rápido e o 3º bloco, 5 s mais lento. A FC foi de 160 no 1º a 170 no último."
        ))
    }

    @Test func heartRateTargetNeverUsesTheZoneTwoBand() throws {
        let run = WorkoutPageFixtures.continuous([300, 302, 301], target: .heartRateZone(3))
        let section = try #require(WorkoutChartText.mains(WorkoutSectionBuilderTests.sections(run, name: "Rodagem 3 km")).first)
        #expect(WorkoutChartText.heartRateBand(section, easyHeartRate: 137 ... 144) == nil)
        #expect(WorkoutChartText.labels(section, easyHeartRate: 137 ... 144).heartRateBand?.hasPrefix("alvo ") == true)
    }

    @Test func easyRunsShowTheZoneTwoBand() {
        let blocks = buildBlocks(F.easy.structure, zones: SyntheticRun.zones)
        #expect(WorkoutChartText.easyHeartRate(blocks, workoutName: "Rodagem 10 km", zones: SyntheticRun.zones) == 137 ... 144)
        #expect(WorkoutChartText.easyHeartRate(blocks, workoutName: "Prova 10 km", zones: SyntheticRun.zones) == nil)
        #expect(WorkoutChartText.easyHeartRate(blocks, workoutName: "Rodagem 10 km", zones: nil) == nil)
    }

    @Test func scaleFollowsTheRepeatsAndCutsTheWarmup() throws {
        let scale = WorkoutBarScale(main: [251, 252, 260], others: [320, 325], target: WorkoutPaceTarget(fast: 250, slow: 256))
        #expect(scale.ticks == [250, 255, 260])
        #expect(try #require(scale.cutTick) == 320)
        #expect(scale.share(260) > scale.share(320))
        #expect(scale.share(320) >= scale.share(325))
        let continuous = WorkoutBarScale(main: [290, 310], others: [], target: nil)
        #expect(continuous.cutTick == nil)
        #expect(continuous.ticks == [290, 300, 310, 320])
    }

    @Test func layoutSpreadsTheBarsOverTheWidth() throws {
        let sections = WorkoutSectionBuilderTests.sections(F.threshold, name: "Limiar")
        let layout = WorkoutChartLayout(WorkoutSectionBuilder.groups(sections), strides: [], width: 370)
        let last = try #require(layout.bars.last)
        #expect(abs(last.x + last.width - 370) < 0.5)
        #expect(zip(layout.bars, layout.bars.dropFirst()).allSatisfy { $0.x + $0.width <= $1.x })
        #expect(layout.numbered.count == 6)
    }
}
