import Metrics
import Testing
import TrainingCore
@testable import Insights

private func steadyEfforts() -> [Effort] {
    (0..<120).map { index in
        Effort(distance: 5_000, seconds: 1_500 - Double(index % 9), day: daysAgo(index * 3), kind: index.isMultiple(of: 4) ? .split5k : .threshold)
    }
}

private func sameSeries(_ lhs: [(Day, Double)], _ rhs: [(Day, Double)]) -> Bool {
    lhs.map(\.0) == rhs.map(\.0) && lhs.map(\.1) == rhs.map(\.1)
}

@Suite struct PredictionCacheTests {
    @Test func cachedOutlookMatchesFreshComputation() {
        let efforts = steadyEfforts()
        let cached = raceOutlook(distance: 10_000, raceDay: fixtureToday.adding(days: 40), goalSeconds: 2_900, efforts: efforts, today: fixtureToday)
        let again = raceOutlook(distance: 10_000, raceDay: fixtureToday.adding(days: 40), goalSeconds: 2_900, efforts: efforts, today: fixtureToday)
        let fresh = computeRaceOutlook(distance: 10_000, raceDay: fixtureToday.adding(days: 40), goalSeconds: 2_900, efforts: efforts, today: fixtureToday)
        #expect(sameSeries(cached.series, fresh.series))
        #expect(sameSeries(again.series, fresh.series))
        #expect(cached.today == fresh.today)
        #expect(cached.raceDay == fresh.raceDay)
        #expect(cached.projection == fresh.projection)
    }

    @Test func newEffortChangesTheOutlook() {
        let efforts = steadyEfforts()
        let before = raceOutlook(distance: 10_000, raceDay: nil, goalSeconds: nil, efforts: efforts, today: fixtureToday)
        let faster = efforts + [Effort(distance: 10_000, seconds: 2_500, day: fixtureToday, kind: .race)]
        let after = raceOutlook(distance: 10_000, raceDay: nil, goalSeconds: nil, efforts: faster, today: fixtureToday)
        #expect(after.today == predict(distance: 10_000, efforts: faster, on: fixtureToday))
        #expect(after.today != before.today)
    }

    @Test func newDayChangesTheOutlook() {
        let efforts = steadyEfforts()
        let tomorrow = fixtureToday.adding(days: 1)
        let today = raceOutlook(distance: 10_000, raceDay: nil, goalSeconds: nil, efforts: efforts, today: fixtureToday)
        let next = raceOutlook(distance: 10_000, raceDay: nil, goalSeconds: nil, efforts: efforts, today: tomorrow)
        #expect(today.series.last?.0 == fixtureToday)
        #expect(next.series.last?.0 == tomorrow)
        #expect(next.today == predict(distance: 10_000, efforts: efforts, on: tomorrow))
    }

    @Test func predictionTableMatchesPredictAndSeesNewEfforts() {
        let efforts = steadyEfforts()
        let distances = [5_000.0, 10_000, 21_097.5, 42_195]
        let days = (0..<30).map { fixtureToday.weekStart.adding(days: -$0 * 7) } + [fixtureToday]
        let table = predictionTable(distances: distances, efforts: efforts, days: days)
        for day in days {
            for distance in distances {
                #expect(table[day]?[distance] == predict(distance: distance, efforts: efforts, on: day))
            }
        }
        let faster = efforts + [Effort(distance: 5_000, seconds: 1_100, day: fixtureToday, kind: .race)]
        let updated = predictionTable(distances: distances, efforts: faster, days: days)
        #expect(updated[fixtureToday]?[5_000] == predict(distance: 5_000, efforts: faster, on: fixtureToday))
        #expect(updated[fixtureToday]?[5_000] != table[fixtureToday]?[5_000])
    }
}
