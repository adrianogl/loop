import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights
@testable import loop

@Suite struct DetailedKilometerTextTests {
    private typealias T = DetailedKilometerText

    private func analysis(_ paces: [Double], climbs: [Int: Double] = [:], strides: DetailedStrides? = nil, kilometers: Double? = nil) -> DetailedAnalysis {
        let splits = paces.enumerated().map { DetailedSplit(km: $0.offset + 1, paceSeconds: $0.element, heartRate: 140 + Double($0.offset), climb: climbs[$0.offset + 1] ?? 0) }
        let current = DetailedRunPoint(activityId: 1, day: Day(iso: "2026-12-28")!, pace: 298, heartRate: 151, kilometers: kilometers ?? Double(paces.count))
        var analysis = DetailedAnalysis(
            kind: .easy, kpis: DetailedKPIs(), splits: splits, fadeKm: nil, pauseKilometers: [], current: current, similar: [], comparison: nil,
            plannedMeters: nil, windowDays: 90, readinessDays: 0, findings: [], recommendations: []
        )
        analysis.strides = strides
        return analysis
    }

    private func plain(_ text: String) -> String { text.replacing("\u{2060}", with: "") }

    @Test func eachKilometerHasItsValueAndTheShortestBarIsHalf() {
        let analysis = analysis([303, 319, 289])
        let pace = T.chart(analysis, paces: nil, metric: .pace)
        let heartRate = T.chart(analysis, paces: nil, metric: .heartRate)

        #expect(pace.rows.map(\.label) == ["km 1", "2", "3"])
        #expect(pace.rows.map(\.value) == ["5:03", "5:19", "4:49"])
        let first: Double = 1 - 14.0 / 30 / 2
        let average: Double = 1 - 9.0 / 30 / 2
        let firstHeartRate: Double = 1 - 2.0 / 15 / 2
        #expect(abs(pace.rows[0].share - first) < 0.001)
        #expect(pace.rows[1].share == 0.5)
        #expect(pace.rows[2].share == 1)
        #expect(abs((pace.average ?? 0) - average) < 0.001)
        #expect(heartRate.rows.map(\.value) == ["140", "141", "142"])
        #expect(abs(heartRate.rows[0].share - firstHeartRate) < 0.001)
        #expect(plain(pace.legend) == "Tracejado: média da rodagem, 4:58/km. Barra mais longa é mais rápida.")
        #expect(heartRate.legend == "Tracejado: média da rodagem, 151 bpm. Barra mais longa é FC maior.")
    }

    @Test func climbAndPauseStayInTheirKilometer() {
        var analysis = analysis([300, 319, 300], climbs: [2: 35])
        let level = WorkoutFormat.clock(analysis.splits[1].levelPace)
        analysis.pauseKilometers = [1.4, 2.2, 2.8]
        analysis.pauseSeconds = [124, 30, 60]
        let rows = T.chart(analysis, paces: nil, metric: .pace).rows

        #expect(rows.map(\.note) == [nil, "subida de 35 m, igual a \(level) no plano · pausa de 2:04", "pausas de 0:30 e 1:00"])
        #expect(plain(rows[1].spoken) == "km 2, 5:19/km, FC 141, subida de 35 m, igual a \(level) no plano, pausa de 2:04")
    }

    @Test func lastPartIsWrittenInMeters() {
        var analysis = analysis([300, 300], kilometers: 2.4)
        var last = DetailedSplit(km: 3, paceSeconds: 295, heartRate: 153)
        last.meters = 390
        analysis.partialSplit = last
        analysis.pauseKilometers = [2.39]
        analysis.pauseSeconds = [20]
        let row = T.chart(analysis, paces: nil, metric: .pace).rows.last

        #expect(row?.label == "400 m")
        #expect(row?.value == "4:55")
        #expect(row?.note == "pausa de 0:20")
        #expect(row.map { plain($0.spoken) } == "últimos 400 m, 4:55/km, FC 153, pausa de 0:20")
    }

    @Test func stridesHaveTheirOwnRow() {
        let strides = DetailedStrides(count: 6, meters: 100, paceSeconds: 213, maxHeartRate: 171)
        let analysis = analysis([300, 300], strides: strides)

        #expect(T.strides(analysis, metric: .pace) == DetailedStridesRow(title: "6 strides de 100 m", value: "3:33"))
        #expect(T.strides(analysis, metric: .heartRate) == DetailedStridesRow(title: "6 strides de 100 m", value: "até 171"))
        #expect(T.stridesTitle(DetailedStrides(count: 1, meters: 80, paceSeconds: 213, maxHeartRate: nil)) == "1 stride de 80 m")
        #expect(T.stridesTitle(DetailedStrides(count: 4, meters: nil, paceSeconds: 213, maxHeartRate: nil)) == "4 strides")
        #expect(T.stridesTitle(DetailedStrides(count: 6, meters: 100, paceSeconds: 213, maxHeartRate: nil, isHills: true)) == "6 × 100 m em subida")
        #expect(T.strides(self.analysis([300]), metric: .pace) == nil)
    }
}
