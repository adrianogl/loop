import GarminAPI
import Insights
import LoopCore
import WorkoutAnalysis

enum PlanDoneRowKind: Equatable {
    case distance, time, pace, heartRate, progression, aerobicEffect, load, goal, anaerobicEffect, highZones
}

struct PlanDoneRow: Equatable, Identifiable {
    let kind: PlanDoneRowKind
    let title: String
    let planned: String?
    let done: String
    let word: String?

    var id: PlanDoneRowKind { kind }
}

struct PlanDoneTable: Equatable {
    let rows: [PlanDoneRow]
    var effectLabel: String?

    var showsLoad: Bool { rows.contains { $0.kind == .load } }
}

struct PlanDoneFacts {
    let check: CompletedCheck
    let movingSeconds: Double?
    let timerSeconds: Double?
    let blocks: [WorkoutBlock]
    let effect: TrainingEffectData?
}

enum PlanDonePlan: Equatable {
    case trainer(TrainerWorkout)
    case garmin(PlannedWorkout)
}

struct PlanDoneKey: Equatable {
    let model: ObjectIdentifier?
    let planned: TrainerWorkout?
    let garminPlan: PlannedWorkout?
    let checkedGarmin: Bool
    let easyBand: PaceBand?
}
