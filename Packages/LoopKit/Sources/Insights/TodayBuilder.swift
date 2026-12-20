import Foundation
import Metrics
import Reports
import Storage
import SwiftData
import Sync
import LoopCore

public func todaySummary(context: ModelContext, today: Day, now: Date = .now, calendar: Calendar = .current) throws -> TodaySummary {
    typealias C = InsightsConstants
    let activities = try fetchActivities(context, since: today.adding(days: -C.raceHistoryDays), through: today)
    let builder = ReportBuilder(context: context, today: today)
    let load = builder.dailyLoad(activities)
    let efforts = try builder.efforts(from: activities)
    let race = try targetRace(in: context, today: today)
    let raceDay = race.flatMap { Day(iso: $0.day) }
    let records = Dictionary(
        try fetchDaily(context, since: today.adding(days: -(C.readinessHistoryDays + C.readinessChartDays)), through: today),
        uniquingKeysWith: { first, _ in first }
    )
    func input(on day: Day) -> ReadinessInput? {
        records[day]?.readinessInput(acuteChronic: acuteChronicRatio(dailyLoad: load, on: day.adding(days: -1)))
    }
    func breakdown(on day: Day) -> ReadinessBreakdown? {
        let history = (1...C.readinessHistoryDays).reversed().compactMap { input(on: day.adding(days: -$0)) }
        return input(on: day).flatMap { readinessBreakdown(today: $0, history: history) }
    }
    let fromYesterday = breakdown(on: today) == nil && breakdown(on: today.adding(days: -1)) != nil
    let readinessDay = fromYesterday ? today.adding(days: -1) : today
    let dayStarted = records[today].map { $0.bodyBatteryMorningMax != nil || $0.stressAvg != nil } ?? false
    let missingNight = fromYesterday && dayStarted && calendar.component(.hour, from: now) >= C.missingNightHour
    let todayInput = input(on: readinessDay)
    let history = (1...C.readinessHistoryDays).reversed().compactMap { input(on: readinessDay.adding(days: -$0)) }
    let runs = activities.filter(isRun)
    let stage = readinessStage(
        today: input(on: today), yesterday: input(on: today.adding(days: -1)), fromYesterday: fromYesterday, missingNight: missingNight,
        hour: calendar.component(.hour, from: now)
    )
    return TodaySummary(
        readiness: todayInput.flatMap { readinessBreakdown(today: $0, history: history) },
        verdict: todayInput.flatMap(readiness)?.verdict,
        supporting: ReadinessSupport(
            hrvVsBaseline: records[today].flatMap(hrvVsBaseline),
            sleepScore: records[today]?.sleepScore,
            acuteChronic: acuteChronicRatio(dailyLoad: load, on: today.adding(days: -1)),
            stress: records[today]?.stressAvg,
            bodyBattery: records[today]?.bodyBatteryMorningMax
        ),
        fitness: fitnessOutlook(dailyLoad: load, today: today, raceDay: raceDay),
        race: raceOutlook(race: race, efforts: efforts, today: today),
        raceCountdownDays: raceDay.map { today.days(until: $0) },
        racePriority: race?.priorityLevel,
        week: weekVolume(runs, today: today),
        predictions: builder.predictions(efforts),
        lastRunId: runs.last?.activityId,
        readinessRaw: readinessRaw(today: todayInput, history: history),
        readinessFromYesterday: fromYesterday,
        readinessMissingNight: missingNight,
        readinessHistory: (0..<C.readinessChartDays).reversed().map { offset in
            let day = readinessDay.adding(days: -offset)
            return ReadinessDayScore(day: day, score: breakdown(on: day)?.score ?? records[day]?.readinessScore)
        },
        readinessStage: stage.stage,
        readinessPending: stage.pending
    )
}

func readinessRaw(today: ReadinessInput?, history: [ReadinessInput]) -> [ReadinessComponent: ReadinessRawValue] {
    typealias C = InsightsConstants
    let extract: [ReadinessComponent: (ReadinessInput) -> Double?] = [
        .hrv: { $0.hrvLastNight },
        .sleep: { $0.sleepScore },
        .bodyBattery: { $0.bodyBatteryMorningMax },
        .load: { $0.acuteChronic },
    ]
    let recent = history.suffix(C.rawNormalWindowDays)
    return extract.mapValues { value in
        let samples = recent.compactMap(value)
        return ReadinessRawValue(
            today: today.flatMap(value),
            normal: samples.count >= C.rawNormalMinimumDays ? samples.reduce(0, +) / Double(samples.count) : nil
        )
    }
}

func hrvVsBaseline(_ record: DailyRecord) -> Double? {
    guard let value = record.hrvLastNight, let low = record.hrvBalancedLow, let high = record.hrvBalancedUpper else { return nil }
    return value - (low + high) / 2
}

func weekVolume(_ runs: [ActivityRecord], today: Day) -> WeekVolume {
    typealias C = InsightsConstants
    var km: [Day: Double] = [:]
    for run in runs {
        km[activityDay(run), default: 0] += (run.distance ?? 0) / C.metersPerKm
    }
    let start = today.weekStart
    var perDay: [Day: Double] = [:]
    var day = start
    while day <= today {
        perDay[day] = km[day] ?? 0
        day = day.adding(days: 1)
    }
    func total(weekStarting first: Day) -> Double {
        (0..<C.daysPerWeek).reduce(0) { $0 + (km[first.adding(days: $1)] ?? 0) }
    }
    let previous = (1...C.previousWeeks).map { total(weekStarting: start.adding(days: -C.daysPerWeek * $0)) }
    let recent = (0..<C.volumeHistoryWeeks).reversed().map { offset in
        let first = start.adding(days: -C.daysPerWeek * offset)
        return WeekTotal(start: first, kilometers: total(weekStarting: first))
    }
    return WeekVolume(
        perDay: perDay,
        total: perDay.values.reduce(0, +),
        lastWeek: previous.first ?? 0,
        average4Weeks: previous.reduce(0, +) / Double(C.previousWeeks),
        recentWeeks: recent
    )
}
