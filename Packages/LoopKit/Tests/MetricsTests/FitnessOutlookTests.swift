import Testing
import LoopCore
@testable import Metrics

private let today = Day(year: 2026, month: 11, day: 9)

private func constantLoad(_ value: Double, days: Int) -> [Day: Double] {
    var result: [Day: Double] = [:]
    for offset in 0..<days { result[today.adding(days: -offset)] = value }
    return result
}

@Test func taperRaisesFormOnRaceDay() throws {
    let raceDay = today.adding(days: 30)
    let outlook = fitnessOutlook(dailyLoad: constantLoad(60, days: 120), today: today, raceDay: raceDay)
    let todayForm = try #require(outlook.history.last?.form)
    let raceForm = try #require(outlook.raceDayForm)
    #expect(raceForm > todayForm)
    #expect(outlook.projection.last?.day == raceDay)
    let peak = try #require(outlook.peakFitness)
    let finalFitness = try #require(outlook.projection.last?.fitness)
    #expect(peak > finalFitness)
}

@Test func raceTodayUsesTodayFormWithoutProjection() {
    let outlook = fitnessOutlook(dailyLoad: constantLoad(60, days: 120), today: today, raceDay: today)
    #expect(outlook.projection.isEmpty)
    #expect(outlook.raceDayForm == outlook.history.last?.form)
}

@Test func noRaceProjectsThirtyDaysFlat() {
    let outlook = fitnessOutlook(dailyLoad: constantLoad(60, days: 120), today: today, raceDay: nil)
    #expect(outlook.projection.count == 30)
    #expect(outlook.projection.first?.day == today.adding(days: 1))
    #expect(outlook.raceDayForm == nil)
    #expect(outlook.history.count == 120)
    #expect(outlook.history.last?.day == today)
}

@Test func peakFitnessIgnoresPastHistory() throws {
    var load: [Day: Double] = [:]
    for offset in 61...120 { load[today.adding(days: -offset)] = 80 }
    for offset in 0...60 { load[today.adding(days: -offset)] = 20 }
    let outlook = fitnessOutlook(dailyLoad: load, today: today, raceDay: today.adding(days: 30))
    let todayPoint = try #require(outlook.history.last)
    let expected = ([todayPoint] + outlook.projection).map(\.fitness).max()
    let historyPeak = try #require(outlook.history.map(\.fitness).max())
    #expect(outlook.peakFitness == expected)
    #expect(try #require(outlook.peakFitness) < historyPeak)
}

@Test func fitnessTodayUsesTheWholeLoadHistory() throws {
    let load = constantLoad(50, days: 455)
    let first = try #require(load.keys.min())
    let whole = try #require(fitnessFatigueForm(dailyLoad: load, from: first, to: today).last)

    let outlook = fitnessOutlook(dailyLoad: load, today: today, raceDay: today.adding(days: 14))

    let point = try #require(outlook.history.last)
    #expect(point == whole)
    #expect(abs(point.fitness - 50) < 0.01)
    #expect(outlook.history.count == 120)
    #expect(outlook.history.first?.day == today.adding(days: -119))
    #expect(outlook.projection.first?.day == today.adding(days: 1))
    let form = try #require(outlook.raceDayForm)
    #expect(abs(form - 11.9) < 0.1)
}

@Test func shortLoadHistoryKeepsTheChartWindow() {
    let outlook = fitnessOutlook(dailyLoad: constantLoad(40, days: 30), today: today, raceDay: nil)

    #expect(outlook.history.count == 120)
    #expect(outlook.history.first?.fitness == 0)
}
