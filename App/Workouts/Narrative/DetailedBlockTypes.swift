import FITReader
import WorkoutAnalysis

enum DetailedBlockRole: Equatable {
    case warmup, series, cooldown, strides
}

struct DetailedLap: Equatable {
    let pace: Double
    let levelPace: Double
    let place: DetailedTargetPlace?
}

struct DetailedRep: Identifiable, Equatable {
    let id: Int
    let position: Int
    let pace: Double?
    let heartRate: Int?
    let isOnTarget: Bool
    let status: BlockStatus
    let laps: [DetailedLap]
    let dropsLastLap: Bool

    var isFinished: Bool { pace != nil && place != .unfinished }
    var opensAboveTarget: Bool { place == .slightlyFaster || place == .faster }

    var place: DetailedTargetPlace? {
        switch status {
        case .inTarget: .inside
        case .faster: isOnTarget ? .slightlyFaster : .faster
        case .slower: .slower
        case .aboveTarget: .heartRateAbove
        case .belowTarget: .heartRateBelow
        case .incomplete, .notExecuted: .unfinished
        case .noTarget: nil
        }
    }
}

struct DetailedBlock: Identifiable, Equatable {
    let id: String
    let role: DetailedBlockRole
    let title: String
    let size: String?
    let noun: String
    let pluralNoun: String
    let meters: Double
    let pace: Double?
    let heartRate: Int?
    let target: StepTarget?
    let reps: [DetailedRep]
    let strides: String?

    var asksPace: Bool {
        if case .speed = target { return true }
        return false
    }

    var showsChart: Bool { role == .series }
    var abandonsLast: Bool { reps.last?.place == .unfinished }
}

struct DetailedBlockChart: Equatable {
    let shares: [Double]
    let band: ClosedRange<Double>?
}
