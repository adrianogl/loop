import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct BlockSeriesTargetTests {
    private typealias F = WorkoutFeedbackFixtures

    private static let slowTarget = F.pace(250, 260)
    private static let fastTarget = F.pace(220, 230)

    @Test func equalSizesWithDifferentTargetsAreSeparateSeries() {
        let blocks = F.series([255, 255, 255], meters: 400, target: Self.slowTarget) + F.series([225, 225], meters: 400, target: Self.fastTarget, from: 4)

        let series = BlockSeriesBuilder.series(blocks)

        #expect(series.map(\.positions) == [[0, 1, 2], [3, 4]])
        #expect(series.map(\.target) == [Self.slowTarget, Self.fastTarget])
    }

    @Test func eachSeriesIsComparedOnlyWithItsOwnTarget() throws {
        let blocks = F.series([255, 255, 255], meters: 400, target: Self.slowTarget) + F.series([225, 225], meters: 400, target: Self.fastTarget, from: 4)

        let summary = F.summary(blocks)
        let evidence = summary.entries.compactMap(\.evidence)

        #expect(summary.headline == "Treino cumprido")
        #expect(evidence.contains { $0.contains("4:15") && $0.contains("alvo 4:10–4:20") && !$0.contains("3:40") })
        #expect(evidence.contains { $0.contains("3:45") && $0.contains("alvo 3:40–3:50") && !$0.contains("4:10") })
    }

    @Test func missingOneTargetDoesNotCountAgainstTheOtherSeries() {
        let blocks = F.series([255, 255, 255], meters: 400, target: Self.slowTarget) + F.series([255, 255], meters: 400, target: Self.fastTarget, from: 4)
        let detailed = DetailedBlockBuilder.blocks(blocks)

        #expect(detailed.map(\.title) == ["3 × 400 m", "2 × 400 m"])
        #expect(detailed.map { $0.reps.filter(\.isOnTarget).count } == [3, 0])
        #expect(F.summary(blocks).headline != "Treino cumprido")
    }
}
