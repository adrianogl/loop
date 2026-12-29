import FITReader
import Foundation
import Storage
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct DetailedStridesTests {
    private func analysis(_ record: ActivityRecord, history: [ActivityRecord] = [], planned: Double? = nil) throws -> DetailedAnalysis {
        try #require(detailedAnalysis(record: record, history: history, daily: [], plannedMeters: planned))
    }

    @Test func comparisonCountsOnlyTheRunBeforeTheStrides() throws {
        let current = try stridesRun(StridesRunSpec(id: 1))
        let previous = try stridesRun(StridesRunSpec(id: 2, offset: 7, pace: 294, heartRate: 148))
        let plain = try stridesRun(StridesRunSpec(id: 3, offset: 9, kilometers: 12, pace: 302, heartRate: 144, strides: 0))
        plain.averageHR = 144
        let analysis = try analysis(current, history: [previous, plain])

        #expect(analysis.current.pace.map { $0.rounded() } == 298)
        #expect(analysis.current.heartRate == 151)
        #expect(abs(analysis.current.kilometers - 10.4) < 0.001)
        #expect(analysis.current.totalKilometers.map { ($0 * 100).rounded() / 100 } == 11.06)
        #expect(analysis.similar.map(\.activityId) == [3, 2])
        #expect(analysis.similar.map { $0.pace?.rounded() } == [302, 294])
        #expect(analysis.similar.map(\.heartRate) == [144, 148])
        #expect(analysis.similar.map(\.hasStrides) == [false, true])
        #expect(analysis.comparison?.metric(.pace)?.average == 298)
        #expect(analysis.comparison?.metric(.distance)?.value == 10.4)
        #expect(analysis.sameKind.map { ($0.kilometers * 10).rounded() / 10 } == [10.4, 12])
        #expect(analysis.sameKind.map(\.hasStrides) == [true, false])
    }

    @Test func planStillCountsTheWholeRun() throws {
        let analysis = try analysis(try stridesRun(StridesRunSpec(id: 1)), planned: 11_000)
        let distance = try #require(analysis.comparison?.metric(.distance))

        #expect(distance.value == 10.4)
        #expect(distance.planned == 11)
        #expect(distance.done == 11.1)
        #expect(distance.tone == .better)
        #expect(analysis.finding(.completion) == nil)
        #expect(analysis.comparison?.headline.primary != "Ficou abaixo do plano.")
    }

    @Test func shortPlanQuotesTheWholeRun() throws {
        let analysis = try analysis(try stridesRun(StridesRunSpec(id: 1)), planned: 20_000)

        #expect(analysis.comparison?.headline.secondary == "11,1 de 20,0 km planejados.")
    }

    @Test func stridesHaveTheirOwnNumbers() throws {
        let strides = try #require(analysis(try stridesRun(StridesRunSpec(id: 1))).strides)

        #expect(strides.count == 6)
        #expect(strides.meters == 100)
        #expect(strides.paceSeconds.map { $0.rounded() } == 210)
        #expect(strides.maxHeartRate == 165)
        #expect(!strides.isHills)
        #expect(try analysis(try stridesRun(StridesRunSpec(id: 1, strides: 0))).strides == nil)
    }

    @Test func restBetweenStridesIsNotAPause() throws {
        let analysis = try analysis(try stridesRun(StridesRunSpec(id: 1, pauseAtMeters: 5_400)))

        #expect(analysis.pauseKilometers == [5.4])
        #expect(analysis.pauseSeconds == [64])
        #expect(analysis.current.pace.map { $0.rounded() } == 298)
    }

    @Test func partialKilometerIsOnlyForTheScreen() throws {
        let record = try stridesRun(StridesRunSpec(id: 1))
        let analysis = try analysis(record)
        let run = PreparedRun(record)

        #expect(analysis.splits.count == 10)
        #expect(run.fadeKm == fadeKilometer(analysis.splits.map(\.levelPace)))
        #expect(run.drift == decoupling(analysis.splits))
        #expect(run.startPace == openingPace(analysis.splits))
        let rows = analysis.kilometers(paces: nil)
        #expect(rows.map(\.id) == Array(1...11))
        #expect(rows.dropLast().allSatisfy { $0.partialMeters == nil })
        #expect(rows.last?.partialMeters == 400)
        #expect(rows.last.map { $0.split.paceSeconds.rounded() } == 298)
    }

    @Test func aSlowPartialKilometerDoesNotChangeTheRules() {
        var rows = (0...600).map { FITSample(t: Double($0) * 3, heartRate: 150, distance: Double($0) * 10) }
        let whole = detailedSplits(rows)
        rows += (1...40).map { FITSample(t: 1_800 + Double($0) * 6, heartRate: 170, distance: 6_000 + Double($0) * 10) }
        let parts = detailedSplitParts(rows)

        #expect(parts.full == whole)
        #expect(detailedSplits(rows) == whole)
        #expect(parts.partial?.km == 7)
        #expect(parts.partial?.paceSeconds == 600)
        #expect(parts.partial?.meters == 400)
        #expect(parts.partial?.heartRate == 170)
    }

    @Test func aTinyRestOfTheRunHasNoRow() {
        let rows = (0...205).map { FITSample(t: Double($0) * 3, heartRate: 150, distance: Double($0) * 10) }

        #expect(detailedSplitParts(rows).full.count == 2)
        #expect(detailedSplitParts(rows).partial == nil)
    }

    @Test func aLastKilometerCutByTheSampleGapKeepsItsNumber() throws {
        let record = makeRun(id: 1, offset: 0, name: "Rodagem", kilometers: 10)
        record.samplesData = try JSONEncoder().encode((0...588).map { FITSample(t: Double($0) * 5, heartRate: 150, distance: Double($0) * 17) } + [FITSample(t: 2_942, heartRate: 150, distance: 10_000)])
        let rows = try analysis(record).kilometers(paces: nil)

        #expect(rows.last?.id == 10)
        #expect(rows.last?.partialMeters == nil)
    }
}
