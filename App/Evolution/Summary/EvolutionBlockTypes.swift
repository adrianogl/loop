import Foundation

struct EvolutionBlockData: Identifiable {
    let label: String
    var isRace = false
    var caption: String?
    let value: String
    let change: EvolutionBlockChange?
    var target: EvolutionBlockTarget?
    var notes: [EvolutionBlockNote] = []
    let sparkline: EvolutionSparklineData
    let route: EvolutionRoute

    var id: EvolutionRoute { route }
}

struct EvolutionBlockChange: Equatable {
    let text: String
    let trend: DSTrend
}

struct EvolutionBlockTarget: Equatable {
    let time: String
    let remaining: String
}

struct EvolutionBlockNote: Identifiable, Equatable {
    let text: String
    let isRecord: Bool

    var id: String { text }
}

struct EvolutionSparklineData {
    let points: [ChartPoint]
    let domain: ClosedRange<Double>?
    let lowerIsBetter: Bool
}
