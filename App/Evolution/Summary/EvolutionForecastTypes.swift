import LoopCore

struct EvolutionForecastRule {
    let value: Double
    let isBelow: Bool
}

struct EvolutionForecastScale: Equatable {
    let domain: ClosedRange<Double>
    let marks: [Double]
}

struct EvolutionForecastSelection: Equatable {
    let meters: Double
    let day: Day
}
