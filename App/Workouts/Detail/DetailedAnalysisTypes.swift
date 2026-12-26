import Foundation
import Insights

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

enum DetailedKilometerMetric: Hashable, Sendable {
    case pace, heartRate
}

struct DetailedComparedRow: Identifiable, Equatable {
    let id: Int64
    let title: String
    let pace: String
    let heartRate: String?
    let isCurrent: Bool
    let isOtherFormat: Bool
}
