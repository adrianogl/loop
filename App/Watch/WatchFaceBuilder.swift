import Foundation
import GarminAPI
import Insights
import RemoteSync
import Storage
import SwiftData
import TrainingCore

enum WatchFaceBuilder {
    private typealias C = WatchFaceConstants

    static func face(context: ModelContext, summary: TodaySummary, today: Day, planned: [PlannedWorkout], weeklyGoalKm: Int, weather: [HourlyWeather] = [], events: [WatchEvent]? = nil, trainingStatus: String? = nil, nextWeek: String? = nil, run: WatchFaceRun? = nil) -> WatchFace? {
        let race = try? targetRace(in: context, today: today)
        let goal = race == nil ? goalLine(goalSnapshots: (try? goalSnapshots(context: context, today: today)) ?? [], today: today) : nil
        let todayPlan = planned.first { $0.day == today.iso }
        let face = WatchFace(
            vo2Delta: vo2Delta(context: context, today: today),
            weekPlannedKm: weekPlannedKm(planned, today: today),
            weekGoalKm: weeklyGoalKm > 0 ? Double(weeklyGoalKm) : nil,
            workout: todayPlan?.title,
            workoutShape: todayPlan.flatMap { shape($0.steps) },
            workoutTip: todayPlan.flatMap { plan in
                PlannedBriefingBuilder.briefing(PlannedBriefingLoader.input(
                    plan: plan, week: planned, context: context, today: today,
                    weeklyGoalKm: weeklyGoalKm, weather: weather, course: nil
                )).watchTip
            },
            raceName: race?.name ?? goal?.name,
            raceDay: race?.day ?? goal?.day,
            raceGoal: race?.goalSeconds.map { Int($0.rounded()) } ?? goal?.goalSeconds,
            racePrediction: race == nil ? goal?.predictionSeconds : summary.race.raceDay.map { Int($0.mid.rounded()) },
            events: events,
            trainingStatus: trainingStatus,
            nextWeek: nextWeek,
            run: run
        )
        return face == WatchFace() ? nil : face
    }

    static func run(
        plan: PlannedWorkout?, workout: TrainerWorkout?, record: TrainerSentRecord?, weather: [HourlyWeather], today: Day,
        now: Date = .now, timeZone: TimeZone = .current
    ) -> WatchFaceRun? {
        guard let plan, plan.day == today.iso else { return nil }
        let sent = record.flatMap { $0.workoutId == plan.id && $0.kind == .run ? $0 : nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let matched = sent == nil ? nil : workout.flatMap { $0.day == today ? $0 : nil }
        let input = WatchRunInput(
            day: today, title: plan.title, workout: matched, steps: plan.steps,
            intervals: WatchRun.isIntervals(workout: matched, steps: plan.steps),
            course: sent?.courseTargets,
            forecast: weather.map { WatchRunHour(hour: $0.hour, temperature: $0.temperature, dewPoint: $0.dewPoint, radiation: $0.radiation) },
            heat: WatchRun.heatBasis(entries: sent?.dayAdjust, heatShare: sent?.heatShare, hour: calendar.component(.hour, from: now)),
            timeZone: timeZone
        )
        guard let result = WatchRun.plan(input) else { return nil }
        return WatchFaceRun(
            day: result.day, label: result.label, total: result.total, steps: result.steps.map(\.row), ring: result.ring.map(\.row), heat: result.heat.map(\.row)
        )
    }

    static func goalLine(goalSnapshots: [GoalSnapshot], today: Day) -> WatchGoalLine? {
        let candidates = goalSnapshots.compactMap { snapshot -> (GoalSnapshot, Day, TimeGoalProgress)? in
            guard snapshot.kind == .time, let deadline = snapshot.deadline, deadline >= today,
                  case .time(let progress) = snapshot.progress else { return nil }
            return (snapshot, deadline, progress)
        }
        guard let (snapshot, deadline, progress) = candidates.min(by: { $0.1 < $1.1 }) else { return nil }
        return WatchGoalLine(
            name: String(String(format: C.goalNameFormat, kilometersText(snapshot.distanceKm)).prefix(C.goalNameMaxLength)),
            day: deadline.iso,
            goalSeconds: snapshot.targetSeconds.map { Int($0.rounded()) },
            predictionSeconds: progress.todaySeconds.map { Int($0.rounded()) }
        )
    }

    private static func kilometersText(_ kilometers: Double) -> String {
        let whole = kilometers.rounded()
        if abs(kilometers - whole) < C.goalWholeTolerance || kilometers >= C.goalWholeFrom { return String(Int(whole)) }
        return TodayText.decimal(kilometers, fractionDigits: 1)
    }

    static func vo2Delta(context: ModelContext, today: Day) -> Double? {
        let start = today.adding(days: -C.vo2WindowDays)
        let points = ((try? metricSeries(.vo2max, context: context, today: today, period: .sixMonths))?.points ?? [])
            .filter { $0.0 >= start }
        guard let first = points.first?.1, let last = points.last?.1, points.count >= 2 else { return nil }
        return ((last - first) * C.vo2Precision).rounded() / C.vo2Precision
    }

    static func weekPlannedKm(_ planned: [PlannedWorkout], today: Day) -> Double? {
        let start = today.weekStart
        let days = Set((0..<C.daysPerWeek).map { start.adding(days: $0).iso })
        let meters = planned.filter { days.contains($0.day) }.compactMap(\.estimatedMeters)
        guard !meters.isEmpty else { return nil }
        return (meters.reduce(0, +) / C.metersPerKm * C.weekKmPrecision).rounded() / C.weekKmPrecision
    }

    static func shape(_ steps: [PlannedStep]) -> [[Int]]? {
        var parts = steps.flatMap(\.flattened).map { (weight: PlanText.weight($0), zone: PlanText.level($0)) }
        while parts.count > C.shapeMaxSteps {
            parts = stride(from: 0, to: parts.count, by: 2).map { index in
                guard index + 1 < parts.count else { return parts[index] }
                let pair = (parts[index], parts[index + 1])
                return (weight: pair.0.weight + pair.1.weight, zone: max(pair.0.zone, pair.1.zone))
            }
        }
        let total = parts.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return nil }
        return parts.map { [max(1, Int(($0.weight / total * C.shapeWeightScale).rounded())), $0.zone] }
    }

    static func trainingStatusKey(_ phrase: String?) -> String? {
        guard let phrase else { return nil }
        let key = phrase.replacing(/_\d+$/, with: "")
        return C.trainingStatusKeys.contains(key) ? key : nil
    }

    static func nextWeekText(plan: TrainerPlan?, today: Day) -> String? {
        let start = today.weekStart.adding(days: C.daysPerWeek)
        guard let week = plan?.weeks.first(where: { $0.start == start }), plan?.endedOn == nil else { return nil }
        let name = week.isRecovery ? C.lightWeek : C.phaseNames[week.phase] ?? ""
        let kilometers = Int((week.plannedMeters / WorkoutConstants.metersPerKilometer).rounded())
        return String(format: C.nextWeekFormat, name, kilometers)
    }
}
