import Foundation

extension TrainerEngineConstants {
    static let reorderMissedKinds: Set<TrainerDayKind> = [.easy, .threshold, .vo2max, .long]
    static let reorderHardKinds: Set<TrainerDayKind> = [.threshold, .vo2max, .long, .race]
}
