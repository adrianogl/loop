import Foundation

struct EvolutionForecastRule {
    let value: Double
    let isBelow: Bool
}

struct EvolutionForecastScale: Equatable {
    let domain: ClosedRange<Double>
    let marks: [Double]
}

struct ForecastBalloonColumn: Identifiable, Equatable {
    let title: String
    let value: String
    var isMain = false

    var id: String { title }
}
