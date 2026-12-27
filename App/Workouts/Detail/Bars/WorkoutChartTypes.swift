import SwiftUI

struct WorkoutChartResult: Equatable {
    let lead: String
    let rest: String
}

struct WorkoutChartBar: Identifiable, Equatable {
    let bar: WorkoutBar
    let x: CGFloat
    let width: CGFloat

    var id: Int { bar.id }
    var middle: CGFloat { x + width / 2 }
}

struct WorkoutChartGroup: Identifiable, Equatable {
    let id: Int
    let title: String
    let averagePace: Double?
    let x: CGFloat
    let width: CGFloat
}

struct WorkoutChartPoint: Equatable {
    let id: Int
    let x: CGFloat
    let heartRate: Int
}

struct WorkoutChartLabels: Equatable {
    let target: String?
    let average: String?
    let heartRateBand: String?
    let heartRateAverage: String?
    let isHeartRateTarget: Bool
}

struct WorkoutChartPart: Identifiable, Equatable {
    let id: Int
    let section: WorkoutSection
    let x: CGFloat
    let width: CGFloat
}

struct WorkoutChartScope {
    let efforts: [WorkoutBar]
    let noun: (single: String, plural: String)
    let isOrdinal: Bool
    let name: (WorkoutBar) -> String
}

struct WorkoutPaceTarget: Equatable {
    let fast: Double
    let slow: Double
}
