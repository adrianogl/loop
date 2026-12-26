import FITReader

enum DetailedBlockRole: Equatable {
    case warmup, series, cooldown, strides
}

struct DetailedRep: Identifiable, Equatable {
    let id: Int
    let position: Int
    let pace: Double?
    let heartRate: Int?
    let isOnTarget: Bool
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

    var showsChart: Bool { role == .series }
}

struct DetailedBlockChart: Equatable {
    let shares: [Double]
    let band: ClosedRange<Double>?
}
