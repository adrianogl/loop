import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct DetailedComparisonTests {
    private func run(_ pace: Double?, _ heartRate: Double?, _ kilometers: Double, outlier: Bool = false) -> DetailedRunPoint {
        DetailedRunPoint(activityId: Int64(pace ?? 0), day: Day(iso: "2026-12-20")!, pace: pace, heartRate: heartRate, kilometers: kilometers, isOutlier: outlier)
    }

    private func compare(_ current: DetailedRunPoint, _ similar: [DetailedRunPoint], kind: RunKind = .long, planned: Double? = nil, blocks: Bool = false) throws -> DetailedComparison {
        try #require(detailedComparison(kind: kind, current: current, similar: similar, plannedMeters: planned, usesBlocks: blocks, windowDays: 90))
    }

    @Test func farPaceIsOutsideThePattern() {
        #expect(paceOutliers([247, 250, 279, 245, nil]) == [false, false, true, false, false])
        #expect(paceOutliers([247, 279]) == [false, false])
        #expect(paceOutliers([285, 290, 300, 272]) == [false, false, false, false])
    }

    @Test func outlierStaysOutOfTheAverage() throws {
        let comparison = try compare(run(248, 165, 9), [run(246, 163, 9), run(247, 163, 9), run(248, 163, 9), run(279, 140, 5, outlier: true)], kind: .tempo, blocks: true)

        #expect(comparison.metric(.pace)?.average == 247)
        #expect(comparison.metric(.heartRate)?.average == 163)
        #expect(comparison.metric(.distance)?.average == 9)
    }

    @Test func outlierFasterThanTheRunKeepsItFromBeingARecord() throws {
        let similar = [run(300, 155, 18), run(300, 155, 18), run(302, 155, 18), run(265, 140, 18, outlier: true)]
        let comparison = try compare(run(290, 148, 18), similar)

        #expect(comparison.metric(.pace)?.isRecord == false)
        #expect(comparison.metric(.heartRate)?.isRecord == false)
        #expect(comparison.metric(.pace)?.average == 301)
    }

    @Test func lowestHeartRateLeadsTheAnswer() throws {
        let comparison = try compare(run(289, 148, 21.5), [run(285, 154, 17), run(284, 156, 18), run(286, 155, 17.2)])

        #expect(comparison.headline == DetailedHeadline(primary: "Sua FC mais baixa num longão.", secondary: "148 bpm, contra 155 de média.", lead: .heartRate))
        #expect(comparison.metrics.map(\.kind) == [.heartRate, .pace, .distance])
        #expect(comparison.metrics.map(\.tone) == [.better, .worse, .better])
    }

    @Test func theLargerDifferenceLeadsTheAnswer() throws {
        let similar = [run(284, 155, 17), run(284, 155, 17), run(284, 155, 17)]

        #expect(try compare(run(289, 148, 21), similar).headline.lead == .heartRate)
        #expect(try compare(run(304, 148, 21), similar).headline.primary == "Mais lento que seus longões.")
    }

    @Test func toneIsDecidedAfterRounding() throws {
        let comparison = try compare(run(247.4, 163.4, 12), [run(247, 163, 12), run(246.8, 162.8, 12)], kind: .tempo)

        #expect(comparison.metric(.pace)?.tone == .neutral)
        #expect(comparison.metric(.heartRate)?.tone == .neutral)
        #expect(comparison.metric(.pace)?.difference == 0)
    }

    @Test func distanceComparesWithThePlanWhenThereIsOne() throws {
        let done = try compare(run(249, 165, 9.1), [run(247, 163, 11.7)], kind: .tempo, planned: 9_000, blocks: true)
        let short = try compare(run(249, 165, 7), [run(247, 163, 11.7)], kind: .tempo, planned: 9_000, blocks: true)

        #expect(done.metric(.distance)?.tone == .better)
        #expect(short.headline == DetailedHeadline(primary: "Ficou abaixo do plano.", secondary: "7,0 de 9,0 km planejados.", lead: .distance))
        #expect(short.metric(.distance)?.tone == .worse)
    }

    @Test func slowerEasyRunIsNotWorse() throws {
        let comparison = try compare(run(300, 150, 10), [run(290, 150, 10), run(292, 150, 10)], kind: .easy)

        #expect(comparison.metric(.pace)?.tone == .neutral)
        #expect(comparison.headline.primary == "Mais lenta que suas rodagens.")
    }

    @Test func fastestAndFirstOfTheKind() throws {
        let fastest = try compare(run(240, 165, 9), [run(247, 163, 9), run(246, 163, 9), run(248, 163, 9)], kind: .tempo, blocks: true)
        let first = try compare(run(289, 148, 21.5), [])

        #expect(fastest.headline.primary == "Seu limiar mais rápido.")
        #expect(first.headline == DetailedHeadline(primary: "Primeiro longão em 90 dias.", secondary: "4:49/km em 21,5 km.", lead: .pace))
    }

    @Test func otherFormatsOfTheSameKindAreNotTheFirst() throws {
        let comparison = try #require(detailedComparison(
            kind: .intervals, current: run(228, 150, 10), similar: [], plannedMeters: nil, usesBlocks: true, windowDays: 90, hasSameKind: true
        ))

        #expect(comparison.headline.primary == "Nenhum treino de tiros de formato parecido em 90 dias.")
    }
}
