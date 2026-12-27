import FITReader
import Testing
@testable import WorkoutAnalysis

@Suite struct StretchDetailTests {
    private static func block(_ kind: BlockKind, start: Double, seconds: Double, speed: Double) -> WorkoutBlock {
        let meters = speed * seconds
        return WorkoutBlock(
            kind: kind, ordinal: 1, label: "", prescribed: nil,
            laps: [LapSummary(startOffset: start, timerSeconds: seconds, distance: meters, avgSpeed: speed)],
            seconds: seconds, distance: meters, avgSpeed: speed, avgHeartRate: nil, maxHeartRate: nil, dominantZone: nil, status: .noTarget
        )
    }

    private static func samples(from start: Double, seconds: Double, speed: Double, rates: (Int, Int), cadence: Double? = nil, stance: Double? = nil) -> [FITSample] {
        stride(from: 0, to: seconds, by: 5).map { t in
            let rate = Double(rates.0) + Double(rates.1 - rates.0) * t / (seconds - 5)
            return FITSample(t: start + t, heartRate: Int(rate.rounded()), speed: speed, cadence: cadence, stanceTime: stance)
        }
    }

    @Test func readsTheDynamicsOfEachStretch() throws {
        let blocks = [Self.block(.active, start: 0, seconds: 250, speed: 4), Self.block(.active, start: 250, seconds: 200, speed: 5)]
        let samples = Self.samples(from: 0, seconds: 250, speed: 4, rates: (140, 150), cadence: 180, stance: 230)
            + Self.samples(from: 250, seconds: 200, speed: 5, rates: (150, 160), cadence: 200, stance: 210)
        let details = stretchDetails(blocks, samples: samples)
        let first = try #require(details[0])
        let second = try #require(details[1])
        #expect(first.cadence == 180)
        #expect(first.stanceMilliseconds == 230)
        #expect(abs(try #require(first.strideMeters) - 4.0 / 3) < 0.001)
        #expect(second.cadence == 200)
        #expect(first.paces.count == 12 && first.paces.allSatisfy { abs($0 - 250) < 0.001 })
        #expect(second.heartRates.first.map { $0 < 152 } == true && second.heartRates.last.map { $0 > 158 } == true)
        #expect(first.pauseHeartRate == nil)
    }

    @Test func measuresTheHeartRateDropInThePauseAfter() throws {
        let blocks = [Self.block(.active, start: 0, seconds: 240, speed: 4), Self.block(.recovery, start: 240, seconds: 60, speed: 0)]
        let samples = Self.samples(from: 0, seconds: 240, speed: 4, rates: (150, 174)) + Self.samples(from: 240, seconds: 60, speed: 0, rates: (174, 150))
        let details = stretchDetails(blocks, samples: samples)
        #expect(try #require(details[0]).pauseHeartRate == PauseHeartRate(from: 174, to: 150))
        #expect(try #require(details[1]).pauseHeartRate == nil)
        #expect(try #require(details[0]).cadence == nil)
    }

    @Test func skipsTheStartAfterAPauseAndTheStops() throws {
        let blocks = [Self.block(.recovery, start: 0, seconds: 60, speed: 0), Self.block(.active, start: 60, seconds: 240, speed: 4)]
        var active = Self.samples(from: 60, seconds: 240, speed: 4, rates: (150, 170), cadence: 180)
        active[0].speed = 1.5
        active[1].speed = 2.5
        active[20].speed = 0
        active[20].cadence = 40
        let detail = try #require(stretchDetails(blocks, samples: active)[1])
        #expect(detail.paces.allSatisfy { abs($0 - 250) < 0.001 })
        #expect(detail.cadence == 180)
    }

    @Test func shortStretchHasNoCurve() throws {
        let detail = try #require(stretchDetails([Self.block(.active, start: 0, seconds: 25, speed: 5)], samples: Self.samples(from: 0, seconds: 25, speed: 5, rates: (140, 150), cadence: 190))[0])
        #expect(detail.paces.isEmpty && detail.heartRates.isEmpty)
        #expect(detail.cadence == 190)
    }

    @Test func withoutSamplesThereIsNoDetail() {
        #expect(stretchDetails([Self.block(.active, start: 0, seconds: 250, speed: 4)], samples: []) == [nil])
    }
}
