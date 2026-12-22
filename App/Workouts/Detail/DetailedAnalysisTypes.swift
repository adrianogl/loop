import Foundation
import Insights

enum CoachTextState: Equatable {
    case pending
    case generated(String)
    case fallback(String)
}

struct DetailedMetricTile: Identifiable, Equatable {
    let id: DetailedMetricKind
    let caption: String
    let value: String
    let unit: String?
    let status: String?
    let tone: DetailedMetricTone
}

struct DetailedSimilarPoint: Identifiable, Equatable {
    let id: Int64
    let position: Int
    let dateLabel: String
    let value: Double
    let valueLabel: String
    let isCurrent: Bool
    let isOutlier: Bool
}

struct DetailedSimilarSeries: Equatable {
    let points: [DetailedSimilarPoint]
    let average: Double?
    let averageLabel: String?
    let direction: String
    let outlierNote: String?
}

struct DetailedKilometerLegend: Identifiable, Equatable {
    let id: Int
    let text: String
    let zone: Int?
}

enum DetailedKilometerMetric: Hashable, Sendable {
    case pace, heartRate
}
