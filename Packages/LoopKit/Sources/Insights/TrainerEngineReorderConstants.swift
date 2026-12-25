import Foundation
import WorkoutAnalysis

extension TrainerEngineConstants {
    static let reorderMissedKinds: Set<TrainerDayKind> = [.easy, .threshold, .vo2max, .long]
    static let reorderHardKinds: Set<TrainerDayKind> = [.threshold, .vo2max, .long, .race]
    static let weekOriginalsKept = 16
    static let missedStrongKinds: Set<TrainerDayKind> = [.threshold, .vo2max, .long]
    static let missedDisplaceableKinds: Set<TrainerDayKind> = [.easy, .optionalEasy]
    static let missedThresholdRaceMeters = 10_000.0
    static let doneSwapShare = 0.7
    static let doneSwapEasyZones = 3
    static let doneSwapHardSeconds = 600.0
    static let missedHardRunKinds: Set<RunKind> = [.long, .tempo, .intervals, .race]
}
