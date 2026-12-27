import LoopCore

enum StrengthGeneratorConstants {
    static let secondsPerRep = 3
    static let toleranceMinutes = 5.0
    static let maxExtraSets = 4
    static let lowReadiness = 50
    static let raceRestDays = 3
    static let raceWeekDays = 7
    static let raceWeekMinutes = 15
    static let lowReadinessMinutes = 20
    static let recoveryShare = 0.7
    static let qualityKinds: Set<TrainerDayKind> = [.threshold, .vo2max, .long, .race]
    static let legGroups: Set<TrainerStrengthGroup> = [.lower, .fullBody]
    static let mainPatterns: Set<MovementPattern> = [.squat, .hinge, .horizontalPush, .horizontalPull, .verticalPush, .verticalPull]
    static let mainEquipment: Set<StrengthEquipment> = [.barbell, .machine]
    static let coreLikePatterns: Set<MovementPattern> = [.antiExtension, .antiRotation, .lateralCore, .hipStability]
    static let loadedEquipment: Set<StrengthEquipment> = [.barbell, .machine, .cable, .dumbbell, .kettlebell, .medicineBall]
    static let mobilityOrder: [MovementPattern] = [.mobilityHip, .mobilityAnkle, .mobilityThoracic]
    static let patternOrder: [TrainerStrengthGroup: [MovementPattern]] = [
        .lower: [.squat, .hinge, .singleLeg, .calf, .hipStability, .plyo, .lateralCore],
        .upper: [.horizontalPush, .horizontalPull, .verticalPush, .verticalPull, .hinge, .antiRotation, .lateralCore],
        .fullBody: [.squat, .horizontalPull, .hinge, .horizontalPush, .singleLeg, .antiExtension, .calf, .verticalPush, .lateralCore, .antiRotation],
        .mobility: mobilityOrder,
        .core: [.mobilityHip, .antiRotation, .mobilityAnkle, .antiExtension, .hipStability, .mobilityThoracic, .lateralCore, .singleLeg, .hinge, .calf],
    ]
    static let performanceOrder: [TrainerStrengthGroup: [MovementPattern]] = [
        .lower: [.singleLeg, .plyo, .calf, .hipStability, .squat, .hinge, .lateralCore],
        .fullBody: [.singleLeg, .hinge, .plyo, .calf, .squat, .horizontalPull, .hipStability, .antiExtension, .horizontalPush, .lateralCore],
    ]
    static let maintenanceExcluded: Set<MovementPattern> = [.plyo]
    static let staticMobilityWord = "STRETCH"
    static let equipmentPreference: [StrengthEquipment] = [.barbell, .machine, .cable, .dumbbell, .kettlebell, .band, .bodyweight, .medicineBall, .swissBall, .suspension]
    static let comboWords: Set<Substring> = ["TO", "AND", "CIRCUIT", "MATRIX", "COMBO"]
    static let simpleTokenLimit = 4
    static let maxExercises = 8
    static let maxCoreExercises = 12
    static let weightedPrefix = "WEIGHTED_"
    static let advancedWords = ["HIGH_PULL", "BURPEE", "SIFF", "DEFICIT", "JUMP_SHRUG", "THRUSTER", "THRUSTERS", "MAN_MAKERS", "PISTOL", "DEPTH_JUMP", "SQUAT_CLEAN", "ZERCHER", "BOARD", "TRIPLE_STOP", "PARTIAL", "CHEATING", "KIPPING", "QUARTER", "GOOD_MORNING", "ISOMETRIC"]
    static let overheadWord = "OVERHEAD"
    static let assistedWord = "ASSISTED"
    static let maxLightExtraSets = 1
    static let basicExercises: Set<String> = [
        "SQUAT/BARBELL_BACK_SQUAT", "SQUAT/BARBELL_FRONT_SQUAT", "SQUAT/LEG_PRESS", "SQUAT/GOBLET_SQUAT", "SQUAT/DUMBBELL_SQUAT",
        "SQUAT/DUMBBELL_FRONT_SQUAT", "SQUAT/KETTLEBELL_SQUAT", "SQUAT/SQUAT",
        "DEADLIFT/BARBELL_DEADLIFT", "DEADLIFT/ROMANIAN_DEADLIFT", "DEADLIFT/DUMBBELL_DEADLIFT", "DEADLIFT/DUMBBELL_STRAIGHT_LEG_DEADLIFT",
        "DEADLIFT/KETTLEBELL_DEADLIFT",
        "BENCH_PRESS/BARBELL_BENCH_PRESS", "BENCH_PRESS/INCLINE_BARBELL_BENCH_PRESS", "BENCH_PRESS/DUMBBELL_BENCH_PRESS",
        "BENCH_PRESS/INCLINE_DUMBBELL_BENCH_PRESS", "PUSH_UP/PUSH_UP",
        "ROW/BARBELL_ROW", "ROW/BENT_OVER_ROW_WITH_BARBELL", "ROW/SEATED_CABLE_ROW", "ROW/DUMBBELL_ROW", "ROW/ONE_ARM_BENT_OVER_ROW",
        "BANDED_EXERCISES/ROW",
        "SHOULDER_PRESS/OVERHEAD_BARBELL_PRESS", "SHOULDER_PRESS/BARBELL_SHOULDER_PRESS", "SHOULDER_PRESS/MILITARY_PRESS",
        "SHOULDER_PRESS/SEATED_BARBELL_SHOULDER_PRESS", "SHOULDER_PRESS/DUMBBELL_SHOULDER_PRESS",
        "SHOULDER_PRESS/SEATED_DUMBBELL_SHOULDER_PRESS", "SHOULDER_PRESS/OVERHEAD_DUMBBELL_PRESS",
        "PULL_UP/LAT_PULLDOWN", "PULL_UP/WIDE_GRIP_LAT_PULLDOWN", "PULL_UP/CLOSE_GRIP_LAT_PULLDOWN", "PULL_UP/PULL_UP",
        "BANDED_EXERCISES/LATPULL",
    ]
    static let patternEquipmentPreference: [MovementPattern: [StrengthEquipment]] = [
        .verticalPull: [.cable, .machine, .band, .bodyweight, .dumbbell, .barbell, .kettlebell, .suspension, .medicineBall, .swissBall],
    ]
    static let bodyweightFirstPatterns: Set<MovementPattern> = [.plyo, .antiExtension, .mobilityHip, .mobilityAnkle, .mobilityThoracic]
    static let rotationEpoch = Day(year: 2026, month: 1, day: 5)
    static let rotationDays = 28
    static let alternativesCount = 3
}
