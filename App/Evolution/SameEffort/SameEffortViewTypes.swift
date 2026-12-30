import Foundation
import Insights

struct SameEffortLine: Equatable {
    let text: String
    let trend: DSTrend?
}

struct SameEffortDot: Identifiable, Equatable {
    let id: Int64
    let date: Date
    let value: Double
    var isCurrent = false
}

struct SameEffortChartData {
    var dots: [SameEffortDot]
    var line: [ChartPoint] = []
    var limit: Double?
    var domain: ClosedRange<Double>
    var lowerIsUp: Bool
}

enum SameEffortTopic: Hashable, Codable {
    case pace(SameEffortKind)
    case endurance
}

struct SameEffortHeadline: Equatable {
    let primary: String
    let secondary: String
}
