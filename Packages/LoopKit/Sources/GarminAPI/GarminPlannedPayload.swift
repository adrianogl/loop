import Foundation
import LoopCore

public enum GarminPlannedPayload {
    static var running: [String: Any] { ["sportTypeId": 1, "sportTypeKey": "running"] }
    static var strength: [String: Any] { ["sportTypeId": 5, "sportTypeKey": "strength_training"] }
    static var noTarget: [String: Any] { ["workoutTargetTypeId": 1, "workoutTargetTypeKey": "no.target"] }
    static var paceTarget: [String: Any] { ["workoutTargetTypeId": 6, "workoutTargetTypeKey": "pace.zone"] }
    static var heartRateTarget: [String: Any] { ["workoutTargetTypeId": 4, "workoutTargetTypeKey": "heart.rate.zone"] }
    static var distance: [String: Any] { ["conditionTypeId": 3, "conditionTypeKey": "distance"] }
    static var time: [String: Any] { ["conditionTypeId": 2, "conditionTypeKey": "time"] }
    static var reps: [String: Any] { ["conditionTypeId": 10, "conditionTypeKey": "reps"] }
    static var iterations: [String: Any] { ["conditionTypeId": 7, "conditionTypeKey": "iterations"] }
    static let stepTypes: [String: Int] = ["warmup": 1, "cooldown": 2, "interval": 3, "recovery": 4, "rest": 5, "repeat": 6]
    static let metersPerKilometer = 1_000.0

    public static func running(name: String, steps: [PlannedRunStep]) throws -> Data {
        var order = 0
        let list = steps.map { runStep($0, order: &order) }
        return try body(name: name, sport: running, steps: list)
    }

    public static func strength(name: String, exercises: [PlannedStrengthExercise]) throws -> Data {
        var order = 0
        let list: [[String: Any]] = exercises.map { exercise in
            order += 1
            let groupOrder = order
            order += 1
            var work: [String: Any] = executable("interval", order: order)
            work["description"] = plain(exercise.description)
            work["category"] = exercise.category
            if let name = exercise.exerciseName { work["exerciseName"] = name }
            if let seconds = exercise.seconds {
                work["endCondition"] = time
                work["endConditionValue"] = Double(seconds)
            } else {
                work["endCondition"] = reps
                work["endConditionValue"] = Double(exercise.reps ?? 0)
            }
            if let weight = exercise.weight {
                work["weightValue"] = weight
                work["weightUnit"] = ["unitKey": "kilogram"]
            }
            order += 1
            var rest = executable("rest", order: order)
            rest["endCondition"] = time
            rest["endConditionValue"] = Double(exercise.restSeconds)
            return repeatGroup(times: exercise.sets, order: groupOrder, steps: [work, rest])
        }
        return try body(name: name, sport: strength, steps: list)
    }

    public static func plain(_ text: String) -> String {
        text.folding(options: .diacriticInsensitive, locale: Locale(identifier: "pt_BR"))
    }

    private static func runStep(_ step: PlannedRunStep, order: inout Int) -> [String: Any] {
        order += 1
        switch step {
        case .warmup(let meters, let fastest, let slowest, let heartRate):
            return targeted("warmup", meters: meters, fastest: fastest, slowest: slowest, heartRate: heartRate, order: order)
        case .cooldown(let meters, let fastest, let slowest, let heartRate):
            return targeted("cooldown", meters: meters, fastest: fastest, slowest: slowest, heartRate: heartRate, order: order)
        case .recovery(let meters, let fastest, let slowest):
            return targeted("recovery", meters: meters, fastest: fastest, slowest: slowest, heartRate: nil, order: order)
        case .rest(let seconds):
            var rest = executable("rest", order: order)
            rest["endCondition"] = time
            rest["endConditionValue"] = seconds
            return rest
        case .interval(let meters, let fastest, let slowest, let heartRate):
            return targeted("interval", meters: meters, fastest: fastest, slowest: slowest, heartRate: heartRate, order: order)
        case .repeated(let times, let inner):
            let groupOrder = order
            let children = inner.map { runStep($0, order: &order) }
            return repeatGroup(times: times, order: groupOrder, steps: children)
        }
    }

    private static func targeted(_ kind: String, meters: Double, fastest: Double?, slowest: Double?, heartRate: ClosedRange<Int>?, order: Int) -> [String: Any] {
        var step = distanceStep(kind, meters: meters, order: order)
        let hasPace = setPace(fastest: fastest, slowest: slowest, on: &step)
        if let heartRate { setHeartRate(heartRate, on: &step, secondary: hasPace) }
        return step
    }

    private static func setPace(fastest: Double?, slowest: Double?, on step: inout [String: Any]) -> Bool {
        guard let fastest, let slowest, fastest > 0, slowest > 0 else { return false }
        step["targetType"] = paceTarget
        step["targetValueOne"] = metersPerKilometer / max(fastest, slowest)
        step["targetValueTwo"] = metersPerKilometer / min(fastest, slowest)
        return true
    }

    private static func setHeartRate(_ range: ClosedRange<Int>, on step: inout [String: Any], secondary: Bool) {
        let prefix = secondary ? "secondaryTarget" : "target"
        step[secondary ? "secondaryTargetType" : "targetType"] = heartRateTarget
        step[prefix + "ValueOne"] = Double(range.lowerBound)
        step[prefix + "ValueTwo"] = Double(range.upperBound)
    }

    private static func distanceStep(_ kind: String, meters: Double, order: Int) -> [String: Any] {
        var step = executable(kind, order: order)
        step["endCondition"] = distance
        step["endConditionValue"] = meters
        return step
    }

    private static func executable(_ kind: String, order: Int) -> [String: Any] {
        [
            "type": "ExecutableStepDTO",
            "stepOrder": order,
            "stepType": ["stepTypeId": stepTypes[kind] ?? 3, "stepTypeKey": kind],
            "targetType": noTarget,
        ]
    }

    private static func repeatGroup(times: Int, order: Int, steps: [[String: Any]]) -> [String: Any] {
        [
            "type": "RepeatGroupDTO",
            "stepOrder": order,
            "stepType": ["stepTypeId": stepTypes["repeat"] ?? 6, "stepTypeKey": "repeat"],
            "numberOfIterations": times,
            "smartRepeat": false,
            "endCondition": iterations,
            "endConditionValue": Double(times),
            "workoutSteps": steps,
        ]
    }

    private static func body(name: String, sport: [String: Any], steps: [[String: Any]]) throws -> Data {
        let body: [String: Any] = [
            "workoutName": name,
            "sportType": sport,
            "workoutSegments": [["segmentOrder": 1, "sportType": sport, "workoutSteps": steps]],
        ]
        return try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
    }
}

public enum GarminPlannedUpload {
    public static func create(client: GarminAccountClient, body: Data, day: Day) async throws -> Int64 {
        let workoutId = try await createUnscheduled(client: client, body: body)
        do {
            try await schedule(client: client, workoutId: workoutId, day: day)
        } catch {
            try? await delete(client: client, workoutId: workoutId)
            throw error
        }
        return workoutId
    }

    public static func createUnscheduled(client: GarminAccountClient, body: Data) async throws -> Int64 {
        try JSONDecoder().decode(GarminWorkoutUpload.Created.self, from: try await client.post(GarminAccountEndpoints.createWorkoutPath, body: body)).workoutId
    }

    public static func schedule(client: GarminAccountClient, workoutId: Int64, day: Day) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["date": day.iso])
        _ = try await client.post(GarminAccountEndpoints.schedulePathPrefix + String(workoutId), body: body)
    }

    @discardableResult
    public static func unscheduleStrength(client: GarminAccountClient, on day: Day, keeping created: Set<Int64>) async throws -> Int {
        let path = String(format: GarminAccountEndpoints.calendarPathFormat, day.year, day.month - 1)
        let items = try JSONDecoder().decode(CalendarDTO.self, from: try await client.get(path)).calendarItems
        let scheduled = items.filter { item in
            item.itemType == PlannedWorkouts.workoutItem && item.sportTypeKey == strengthSport && item.date == day.iso
                && item.id != nil && !(item.workoutId.map(created.contains) ?? false)
        }
        for item in scheduled {
            guard let id = item.id else { continue }
            _ = try await client.delete(GarminAccountEndpoints.schedulePathPrefix + String(id))
        }
        return scheduled.count
    }

    static let strengthSport = "strength_training"

    public static func delete(client: GarminAccountClient, workoutId: Int64) async throws {
        do {
            _ = try await client.delete(GarminAccountEndpoints.workoutPathPrefix + String(workoutId))
        } catch GarminAccountError.unexpectedResponse(status: notFound) {
            return
        }
    }

    static let notFound = 404
}
