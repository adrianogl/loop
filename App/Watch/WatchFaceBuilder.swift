import Foundation
import GarminAPI
import Insights
import RemoteSync
import Storage
import SwiftData
import LoopCore

enum WatchFaceBuilder {
    private typealias C = WatchFaceConstants

    static func face(context: ModelContext, summary: TodaySummary, today: Day, planned: [PlannedWorkout], weeklyGoalKm: Int, events: [WatchEvent]? = nil, trainingStatus: String? = nil, nextWeek: String? = nil, run: WatchFaceRun? = nil, sendsDoneKm: Bool = true, layout: WatchFaceLayout = .standard, badge: WatchFaceBadge? = nil, plannedCache: [String: Double] = [:], plan: [Day: Double] = [:], gel: GelPlan? = nil, nextRuns: [WatchNextRun] = []) -> WatchFace? {
        let race = try? targetRace(in: context, today: today)
        let goal = race == nil ? goalLine(goalSnapshots: (try? goalSnapshots(context: context, today: today)) ?? [], today: today) : nil
        let todayPlan = planned.first { $0.day == today.iso }
        let face = WatchFace(
            vo2Delta: vo2Delta(context: context, today: today),
            weekPlannedKm: weekPlannedKm(planned, today: today, cache: plannedCache, plan: plan),
            weekDoneKm: sendsDoneKm ? weekDoneKm(context: context, today: today) : nil,
            weekGoalKm: weeklyGoalKm > 0 ? Double(weeklyGoalKm) : nil,
            workout: todayPlan?.title,
            workoutShape: todayPlan.flatMap { shape($0.steps) },
            workoutTip: todayPlan.flatMap { plan in
                var input = PlannedBriefingLoader.input(plan: plan, week: planned, context: context, today: today, weeklyGoalKm: weeklyGoalKm, course: nil)
                input.gel = gel
                return PlannedBriefingBuilder.briefing(input).watchTip
            },
            raceName: race?.name ?? goal?.name,
            raceDay: race?.day ?? goal?.day,
            raceGoal: race?.goalSeconds.map { Int($0.rounded()) } ?? goal?.goalSeconds,
            racePrediction: race == nil ? goal?.predictionSeconds : summary.race.today.map { Int($0.rounded()) },
            events: events,
            nextRuns: pendingRuns(nextRuns, context: context, today: today),
            nextRace: nextRace(context: context, target: race, targetPrediction: summary.race.today, goal: goal, today: today),
            trainingStatus: trainingStatus,
            nextWeek: nextWeek,
            run: run,
            layout: layout,
            badge: badge
        )
        var withoutDone = face
        withoutDone.weekDoneKm = nil
        withoutDone.layout = nil
        return withoutDone == WatchFace() ? nil : face
    }

    static func pendingRuns(_ runs: [WatchNextRun], context: ModelContext, today: Day) -> [WatchNextRun] {
        guard runs.contains(where: { $0.day == today.iso }) else { return runs }
        let iso = today.iso
        let activities = (try? context.fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.localDay == iso }))) ?? []
        return activities.contains { ActivityTypeKey.isRun($0.typeKey) } ? runs.filter { $0.day != iso } : runs
    }

    static func nextRace(context: ModelContext, target: RaceRecord?, targetPrediction: Double?, goal: WatchGoalLine?, today: Day) -> WatchNextRace? {
        let races = (try? context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        guard let race = races.filter({ $0.day >= today.iso }).min(by: { $0.day < $1.day }) else {
            return goal.map { WatchNextRace(name: $0.name, day: $0.day, prediction: $0.predictionSeconds) }
        }
        let prediction = race.id == target?.id ? targetPrediction : racePrediction(race, context: context, today: today)
        return WatchNextRace(name: race.name, day: race.day, prediction: prediction.map { Int($0.rounded()) })
    }

    private static func racePrediction(_ race: RaceRecord, context: ModelContext, today: Day) -> Double? {
        guard race.distance > 0, let efforts = try? raceEfforts(context: context, today: today) else { return nil }
        return raceOutlook(distance: race.distance, goalSeconds: nil, efforts: efforts, today: today).today
    }

    static func run(
        plan: PlannedWorkout?, workout: TrainerWorkout?, record: TrainerSentRecord?, today: Day
    ) -> WatchFaceRun? {
        guard let plan, plan.day == today.iso else { return nil }
        let sent = record.flatMap { $0.workoutId == plan.id && $0.kind == .run ? $0 : nil }
        let matched = sent == nil ? nil : workout.flatMap { $0.day == today ? $0 : nil }
        let input = WatchRunInput(
            day: today, title: plan.title, workout: matched, steps: plan.steps,
            intervals: WatchRun.isIntervals(workout: matched, steps: plan.steps),
            course: sent?.courseTargets
        )
        guard let result = WatchRun.plan(input) else { return nil }
        let blocks = result.blocks.map { block in
            WatchFaceRunBlock(kind: block.kind.rawValue, meters: block.meters, slow: block.slow, fast: block.fast, reps: block.reps, name: block.name)
        }
        return WatchFaceRun(day: result.day, label: result.label, total: result.total, steps: result.steps.map(\.row), blocks: blocks)
    }

    static func badge(earned: [PlanBadgeEarned], streak: Int, today: Day) -> WatchFaceBadge? {
        let todays = earned.filter { $0.day == today }.enumerated()
        guard let latest = todays.max(by: { ($0.element.activityId ?? 0, $0.offset) < ($1.element.activityId ?? 0, $1.offset) })?.element else { return nil }
        return WatchFaceBadge(title: latest.title, day: today.iso, streak: streak)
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
        let points = ((try? metricSeries(.vo2max, context: context, today: today, period: .sixMonths))?.trend ?? [])
            .filter { $0.0 >= start }
        guard let first = points.first?.1, let last = points.last?.1, points.count >= 2 else { return nil }
        return ((last - first) * C.vo2Precision).rounded() / C.vo2Precision
    }

    static func weekPlannedKm(_ planned: [PlannedWorkout], today: Day, cache: [String: Double] = [:], plan: [Day: Double] = [:]) -> Double? {
        let start = today.weekStart
        let days = Set((0..<C.daysPerWeek).map { start.adding(days: $0).iso })
        let garmin = planned.filter { days.contains($0.day) }.compactMap(\.estimatedMeters).reduce(0, +) / C.metersPerKm
        let weeks = TodayModel.plannedWeeks(starts: [], current: start, garminCurrent: garmin, cache: cache, plan: plan)
        guard let kilometers = weeks[start] else { return nil }
        return (kilometers * C.weekKmPrecision).rounded() / C.weekKmPrecision
    }

    static func weekDoneKm(context: ModelContext, today: Day) -> Double {
        let runs = ((try? context.fetch(FetchDescriptor<ActivityRecord>())) ?? []).filter { ActivityTypeKey.isRun($0.typeKey) && $0.hasStart }
        let kilometers = PlannedBriefingLoader.done(runs, from: today.weekStart, through: today)
        return (kilometers * C.weekKmPrecision).rounded() / C.weekKmPrecision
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

    static func nextWeekText(plan: TrainerPlan?, today: Day, released: Day) -> String? {
        let start = today.weekStart.adding(days: C.daysPerWeek)
        guard start <= released, let week = plan?.week(displayedFrom: start), plan?.endedOn == nil else { return nil }
        let name = week.isRecovery ? C.lightWeek : C.phaseName(of: week)
        let kilometers = Int((week.plannedMeters / WorkoutConstants.metersPerKilometer).rounded())
        return String(format: C.nextWeekFormat, name, kilometers)
    }
}
