import FITReader
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct WorkoutSectionBuilderTests {
    static func sections(_ run: SyntheticRun, name: String?) -> [WorkoutSection] {
        let blocks = buildBlocks(run.structure, zones: SyntheticRun.zones)
        return WorkoutSectionBuilder.sections(blocks, kilometers: kilometerSplits(of: blocks, samples: run.samples, zones: SyntheticRun.zones), workoutName: name)
    }

    @Test func intervalsKeepTheOrderAndOneSectionPerSeries() {
        let sections = Self.sections(DetailedNarrativeFixtures.twelve, name: "VO2")
        #expect(sections.map(\.kind) == [.warmup, .strides, .repeats, .repeats])
        #expect(sections.map { $0.efforts.count } == [3, 4, 12, 3])
        #expect(sections[2].title == "12 × 400 m")
        #expect(WorkoutBarText.detail(sections[2])?.hasSuffix("pausa 1:00") == true)
        let groups = WorkoutSectionBuilder.groups(sections)
        #expect(groups.map(\.title) == ["Aquece", "Strides", "12 × 400", "3 × 200"])
        #expect(groups.flatMap(\.bars).contains { $0.isPause })
    }

    @Test func continuousRunHasOneBarPerKilometer() {
        let sections = Self.sections(WorkoutPageFixtures.easy, name: "Rodagem 10 km")
        #expect(sections.map(\.kind) == [.continuous])
        #expect(sections[0].bars.map(\.shortName) == (1 ... 10).map { "km \($0)" })
        #expect(sections[0].title == "Rodagem, 10 km")
        #expect(WorkoutBarText.legend(sections[0].bars).map(\.text) == ["no alvo"])
    }

    @Test func runWithoutTargetNeverSaysOnTarget() {
        let bars = Self.sections(WorkoutPageFixtures.free, name: nil).flatMap(\.bars)
        #expect(bars.allSatisfy { $0.fit == .none })
        #expect(WorkoutBarText.legend(bars).isEmpty)
        #expect(!bars.contains { WorkoutBarText.sentence($0).contains("alvo") })
    }

    @Test func sectionAveragesTimeOverDistance() {
        let threshold = Self.sections(WorkoutPageFixtures.threshold, name: "Limiar")
        #expect(threshold.map(\.kind) == [.warmup, .repeats, .cooldown])
        #expect(threshold[1].averages.paceSeconds?.rounded() == 249)
        #expect(threshold[1].averages.heartRate == 164)
    }

    @Test func legendShowsOnlyWhatAppears() {
        let bars = Self.sections(WorkoutPageFixtures.long, name: "Longão 16 km").flatMap(\.bars)
        #expect(WorkoutBarText.legend(bars).map(\.text) == ["no alvo", "mais rápido", "mais lento"])
        #expect(WorkoutBarText.sentence(bars[13]).contains("16 s mais lento que o alvo de 4:48–4:56"))
    }

    @Test func rowSharesTheWidthByWeightWithAMinimum() {
        let row = WeightedRow(items: [.init(weight: 1), .init(weight: 9)], spacing: 10, minimum: 30)
        #expect(row.widths(total: 210) == [30, 170])
        #expect(WeightedRow(items: [.init(weight: 1), .init(weight: 1)], spacing: 10).widths(total: 210) == [100, 100])
    }
}
