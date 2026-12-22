import Foundation
import GarminAPI
import LoopCore

struct WorkoutRowData: Identifiable, Hashable {
    let activityId: Int64
    let title: String
    let names: [String]
    let dayIso: String
    let dateText: String
    let distanceText: String?
    let durationText: String?
    let paceText: String?
    let hasPrescription: Bool
    var score: Int?
    let kilometers: Double?
    let zoneShares: [Double]
    let weekStart: Day
    var isStrength = false
    var scorePending = false
    var isFreeRun = false
    var recordPill: String?
    var goalPill: String?
    var movingSeconds: Double?
    var averageHeartRate: Double?

    var id: Int64 { activityId }
}

struct WorkoutWeek: Identifiable, Hashable {
    let start: Day
    let kilometers: Double
    let rows: [WorkoutRowData]
    var runCount: Int
    var strengthCount = 0

    var id: Day { start }
}

enum WorkoutSelection: Hashable, Codable {
    case activity(Int64)
    case planned(Int64)
    case strength(Int64)
    case trainerDay(String)
}

struct TrainerPlannedStrength: Equatable {
    let workout: StrengthWorkout
    let sessionId: UUID
}

enum WorkoutPlannedItem: Identifiable {
    case run(PlannedWorkout)
    case strength(StrengthWorkout)
    case trainer(TrainerDayRow)

    var id: String {
        switch self {
        case .run(let plan): "run-\(plan.id)"
        case .strength(let workout): "strength-\(workout.id)-\(workout.day)"
        case .trainer(let row): "trainer-\(row.id)"
        }
    }

    var day: String {
        switch self {
        case .run(let plan): plan.day
        case .strength(let workout): workout.day
        case .trainer(let row): row.workout.day.iso
        }
    }

    var hasRun: Bool {
        switch self {
        case .run: true
        case .strength: false
        case .trainer(let row): row.hasPendingRun
        }
    }

    var hasStrength: Bool {
        switch self {
        case .run: false
        case .strength: true
        case .trainer(let row): !row.pendingStrength.isEmpty
        }
    }
}

struct PlannedVisibility: Equatable {
    let visible: [PlannedWorkout]
    let fromPlanIds: Set<Int64>
}
