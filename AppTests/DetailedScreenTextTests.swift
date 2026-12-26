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
        let series = T.series(analysis(similar), kind: .pace)

        #expect(series.points.map(\.dateLabel) == ["24/11", "09/12", "15/12"])
        #expect(series.average == -246)
        #expect(series.outlierNote == "09/12 (5:00) está fora do padrão e não entra na média.")
    }

    @Test func kilometerNotesExplainClimbAndPause() {
        let rows = [
            kilometer(5, pace: 260), kilometer(7, pace: 255), kilometer(8, pace: 309, climb: 23, isClimb: true),
        ]

        let level = WorkoutFormat.clock(rows[2].split.levelPace)
        #expect(level != "5:09")
        #expect(T.climbs(rows) == ["km 8, subida de 23 m: 5:09, igual a \(level) no plano"])
        var paused = analysis([], kind: .easy)
        #expect(T.pauses(paused) == nil)
        paused.pauseKilometers = [4.5, 6.2, 6.8]
        #expect(T.pauses(paused) == "Pausas nos km 5 e 7.")
    }
}
