import Foundation
import TrainingCore

public enum PlannedWorkouts {
    public static let advisoryProvider = "Treinus"
    static let runSport = "running"
    static let workoutItem = "workout"
    static let repeatType = "RepeatGroupDTO"
    static let timeCondition = "time"
    static let distanceCondition = "distance"
    static let paceTarget = "pace.zone"
    static let heartRateTarget = "heart.rate.zone"
    static let metersPerKilometer = 1_000.0
    static let defaultPaces: [PlannedStepKind: Double] = [
        .warmup: 360, .active: 300, .recovery: 390, .cooldown: 375, .rest: 0, .other: 345,
    ]
    static let kinds: [String: PlannedStepKind] = [
        "warmup": .warmup, "interval": .active, "recovery": .recovery, "cooldown": .cooldown, "rest": .rest,
    ]

    public static func visible(_ workouts: [PlannedWorkout], ignoring providers: Set<String>) -> [PlannedWorkout] {
        workouts.filter { workout in workout.provider.map { !providers.contains($0) } ?? true }
    }

    public static func fetch(client: GarminAccountClient, from first: Day, through last: Day, ignoring providers: Set<String> = []) async throws -> [PlannedWorkout] {
        let items = try await calendarItems(client: client, months: months(from: first, through: last))
        let runs = runItems(items, from: first, through: last).compactMap { item in
            item.workoutId.flatMap { id in item.date.map { (id: id, day: $0, title: item.title) } }
        }
        return try await withThrowingTaskGroup(of: (Int, PlannedWorkout).self) { group in
            for (index, run) in runs.enumerated() {
                group.addTask {
                    let data = try await client.cachedGet(GarminAccountEndpoints.workoutPathPrefix + String(run.id), ttl: GarminReadCacheConstants.workoutDetailTTL)
                    return (index, workout(try JSONDecoder().decode(WorkoutDTO.self, from: data), day: run.day, fallbackTitle: run.title))
                }
            }
            var results: [(Int, PlannedWorkout)] = []
            for try await result in group { results.append(result) }
            return visible(results.sorted { $0.0 < $1.0 }.map(\.1), ignoring: providers)
        }
    }

    public static func scheduledWorkoutIds(client: GarminAccountClient, from first: Day, through last: Day) async throws -> Set<Int64> {
        workoutIds(try await calendarItems(client: client, months: months(from: first, through: last), fresh: true), from: first, through: last)
    }

    public static func scheduledWorkouts(client: GarminAccountClient, from first: Day, through last: Day) async throws -> [ScheduledWorkoutRef] {
        scheduled(try await calendarItems(client: client, months: months(from: first, through: last), fresh: true), from: first, through: last)
    }

    static func scheduled(_ items: [CalendarDTO.Item], from first: Day, through last: Day) -> [ScheduledWorkoutRef] {
        items.compactMap { item in
            guard item.itemType == workoutItem, let id = item.workoutId, let day = item.date.flatMap(Day.init(iso:)),
                  day >= first, day <= last else { return nil }
            return ScheduledWorkoutRef(workoutId: id, title: item.title ?? "", day: day)
        }
    }

    static func workoutIds(_ items: [CalendarDTO.Item], from first: Day, through last: Day) -> Set<Int64> {
        Set(items.compactMap { item in
            guard item.itemType == workoutItem, let id = item.workoutId, let day = item.date.flatMap(Day.init(iso:)),
                  day >= first, day <= last else { return nil }
            return id
        })
    }

    static func months(from first: Day, through last: Day) -> [(Int, Int)] {
        var months: [(Int, Int)] = []
        var year = first.year
        var month = first.month
        while (year, month) <= (last.year, last.month) {
            months.append((year, month))
            month += 1
            if month > 12 {
                month = 1
                year += 1
            }
        }
        return months
    }

    static func calendarItems(client: GarminAccountClient, months: [(Int, Int)], fresh: Bool = false) async throws -> [CalendarDTO.Item] {
        var items: [CalendarDTO.Item] = []
        for (year, month) in months {
            let path = String(format: GarminAccountEndpoints.calendarPathFormat, year, month - 1)
            items += try JSONDecoder().decode(CalendarDTO.self, from: try await client.cachedGet(path, ttl: GarminReadCacheConstants.calendarTTL, force: fresh)).calendarItems
        }
        return items
    }

    static func runItems(_ items: [CalendarDTO.Item], from first: Day, through last: Day) -> [CalendarDTO.Item] {
        workoutItems(items, sport: runSport, from: first, through: last)
    }

    static func workoutItems(_ items: [CalendarDTO.Item], sport: String, from first: Day, through last: Day) -> [CalendarDTO.Item] {
        var seen = Set<Int64>()
        return items.filter { item in
            guard item.itemType == workoutItem, item.sportTypeKey == sport,
                  let iso = item.date, let day = Day(iso: iso), first <= day, day <= last,
                  let id = item.workoutId, !seen.contains(id)
            else { return false }
            seen.insert(id)
            return true
        }
    }

    static func workout(_ dto: WorkoutDTO, day: String, fallbackTitle: String?) -> PlannedWorkout {
        let steps = (dto.workoutSegments ?? []).flatMap { ($0.workoutSteps ?? []).map(step) }
        let estimate = estimate(steps.flatMap(\.flattened))
        return PlannedWorkout(
            id: dto.workoutId,
            day: day,
            title: dto.workoutName.map(WorkoutTitle.clean) ?? fallbackTitle ?? "",
            estimatedSeconds: dto.estimatedDurationInSecs ?? estimate?.seconds,
            estimatedMeters: dto.estimatedDistanceInMeters ?? estimate?.meters,
            steps: steps,
            provider: dto.workoutProvider
        )
    }

    static func estimate(_ steps: [PlannedStep]) -> (meters: Double, seconds: Double)? {
        var meters = 0.0
        var seconds = 0.0
        for step in steps {
            let pace = pace(step)
            if let distance = step.meters {
                meters += distance
                seconds += distance / metersPerKilometer * pace
            } else if let time = step.seconds {
                seconds += time
                meters += pace > 0 ? time / pace * metersPerKilometer : 0
            }
        }
        return meters > 0 ? (meters, seconds) : nil
    }

    static func pace(_ step: PlannedStep) -> Double {
        if case .pace(let fastest, let slowest) = step.target { return (fastest + slowest) / 2 }
        return defaultPaces[step.kind] ?? 0
    }

    static func step(_ dto: StepDTO) -> PlannedStep {
        if dto.type == repeatType {
            return PlannedStep(kind: .other, repeats: dto.numberOfIterations ?? 1, children: (dto.workoutSteps ?? []).map(step))
        }
        let condition = dto.endCondition?.conditionTypeKey
        return PlannedStep(
            kind: kinds[dto.stepType?.stepTypeKey ?? ""] ?? .other,
            seconds: condition == timeCondition ? dto.endConditionValue : nil,
            meters: condition == distanceCondition ? dto.endConditionValue : nil,
            target: target(dto),
            secondaryTarget: dto.secondaryTargetType.flatMap {
                target(key: $0.workoutTargetTypeKey, one: dto.secondaryTargetValueOne, two: dto.secondaryTargetValueTwo, zone: dto.secondaryZoneNumber)
            }
        )
    }

    static func target(_ dto: StepDTO) -> PlannedTarget? {
        target(key: dto.targetType?.workoutTargetTypeKey, one: dto.targetValueOne, two: dto.targetValueTwo, zone: dto.zoneNumber)
    }

    static func target(key: String?, one: Double?, two: Double?, zone: Int?) -> PlannedTarget? {
        switch key {
        case paceTarget:
            guard let one, let two, one > 0, two > 0 else { return nil }
            let paces = [metersPerKilometer / one, metersPerKilometer / two]
            return .pace(fastest: paces.min()!, slowest: paces.max()!)
        case heartRateTarget:
            if let one, let two { return .heartRate(low: min(one, two), high: max(one, two)) }
            return zone.map(PlannedTarget.zone)
        default:
            return zone.map(PlannedTarget.zone)
        }
    }
}
