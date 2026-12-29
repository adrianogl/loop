import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights
@testable import loop

@Suite struct DetailedScreenTextTests {
    private typealias T = DetailedScreenText

    private func run(_ id: Int64, _ iso: String, pace: Double, km: Double, outlier: Bool = false) -> DetailedRunPoint {
        DetailedRunPoint(activityId: id, day: Day(iso: iso)!, pace: pace, heartRate: 150, kilometers: km, isOutlier: outlier)
    }

    private func analysis(_ similar: [DetailedRunPoint], kind: RunKind = .tempo, planned: Double? = 9_000) -> DetailedAnalysis {
        let current = run(1, "2026-12-15", pace: 249, km: 9.1)
        return DetailedAnalysis(
            kind: kind, kpis: DetailedKPIs(), splits: [], fadeKm: nil, pauseKilometers: [], current: current, similar: similar,
            comparison: detailedComparison(kind: kind, current: current, similar: similar, plannedMeters: planned, usesBlocks: true, windowDays: 90),
            plannedMeters: planned, windowDays: 90, readinessDays: 80, findings: [], recommendations: []
        )
    }

    private func kilometer(_ km: Int, pace: Double, climb: Double = 0, isClimb: Bool = false) -> DetailedKilometer {
        DetailedKilometer(
            split: DetailedSplit(km: km, paceSeconds: pace, heartRate: 150, climb: climb, descent: 0),
            zone: 2, isClimb: isClimb
        )
    }

    @Test func captionCountsOnlyTheComparedRuns() {
        let similar = [run(2, "2026-11-24", pace: 246, km: 9), run(3, "2026-12-01", pace: 248, km: 9), run(4, "2026-12-09", pace: 300, km: 9, outlier: true)]

        #expect(T.caption(analysis(similar), title: "Limiar progressivo 9 km") == "Limiar progressivo, 15 de dezembro. Comparado com 2 limiares dos últimos 90 dias.")
        #expect(T.caption(analysis(similar, planned: nil), title: "Cidade Corrida").hasPrefix("Limiar de 9,1 km, 15 de dezembro."))
        #expect(T.caption(analysis([]), title: "Limiar").hasSuffix("Sem limiares para comparar nos últimos 90 dias."))
        var otherFormat = analysis([])
        otherFormat.sameKind = [DetailedKindRun(activityId: 2, kilometers: 9, day: Day(iso: "2026-12-01")!)]
        #expect(T.caption(otherFormat, title: "Limiar").hasSuffix("Sem limiares de formato parecido nos últimos 90 dias."))
    }

    @Test func tilesTellTheDifference() throws {
        let comparison = try #require(analysis([run(2, "2026-11-24", pace: 247, km: 9)]).comparison)
        let tiles = comparison.metrics.map { T.tile($0, usesBlocks: comparison.usesBlocks) }

        #expect(tiles.map(\.caption) == ["pace nos blocos", "FC nos blocos", "distância"])
        #expect(tiles.map(\.value) == ["4:09", "150", "9,1"])
        #expect(tiles.map(\.status) == ["2 s mais lento", "igual à média", "9 no plano"])
    }

    @Test func outlierStaysInTheChartWithANote() {
        let similar = [run(2, "2026-11-24", pace: 246, km: 9), run(4, "2026-12-09", pace: 300, km: 9, outlier: true)]
        let series = T.series(analysis(similar), kind: .pace, today: Day(iso: "2026-12-20")!)

        #expect(series.points.map(\.dateLabel) == ["24/11", "09/12", "15/12"])
        #expect(series.points.map(\.isAbove) == [true, false, false])
        #expect(series.legend == "Tracejado: o treino anterior, 4:06/km. Acima da linha é mais rápido.")
        #expect(series.average == -246)
        #expect(series.outlierNote == "09/12 (5:00) está fora do padrão e não entra na média.")
    }

    @Test func onlyTodayIsCalledToday() {
        let similar = [run(2, "2026-11-24", pace: 246, km: 9), run(3, "2026-12-01", pace: 250, km: 10)]
        let day = Day(iso: "2026-12-15")!

        #expect(T.series(analysis(similar), kind: .pace, today: day).points.last?.dateLabel == "hoje")
        #expect(T.series(analysis(similar), kind: .pace, today: day.adding(days: 1)).points.last?.dateLabel == "15/12")
        #expect(T.series(analysis(similar), kind: .heartRate, today: day).legend == "Tracejado: média dos 2 anteriores, 150 bpm. Acima da linha é FC maior.")
        #expect(T.series(analysis(similar), kind: .distance, today: day).legend == "Tracejado: média dos 2 anteriores, 9,5 km. Acima da linha é mais longo.")
    }

    @Test func distanceTileComparesTheWholeRunWithThePlan() {
        let metric = DetailedMetric(kind: .distance, value: 10.4, average: 10, planned: 11, tone: .better, isRecord: false, done: 11.3)

        #expect(T.tile(metric, usesBlocks: false).value == "10,4")
        #expect(T.tile(metric, usesBlocks: false).status == "11,3 de 11 no plano")
    }
}
