import LoopCore

public enum DetailedMetricKind: String, Sendable, Equatable, CaseIterable {
    case pace, heartRate, distance
}

public enum DetailedDirection: Sendable, Equatable {
    case lower, same, higher
}

public enum DetailedMetricTone: Sendable, Equatable {
    case better, worse, neutral
}

public struct DetailedMetric: Sendable, Equatable, Identifiable {
    public var kind: DetailedMetricKind
    public var value: Double
    public var average: Double?
    public var planned: Double?
    public var tone: DetailedMetricTone
    public var isRecord: Bool
    public var done: Double?

    public var id: DetailedMetricKind { kind }
    public var difference: Double? { average.map { value - $0 } }
}

public struct DetailedHeadline: Sendable, Equatable {
    public var primary: String
    public var secondary: String
    public var lead: DetailedMetricKind
}

public struct DetailedComparison: Sendable, Equatable {
    public var metrics: [DetailedMetric]
    public var headline: DetailedHeadline
    public var usesBlocks: Bool

    public func metric(_ kind: DetailedMetricKind) -> DetailedMetric? {
        metrics.first { $0.kind == kind }
    }

    public var highlight: DetailedMetric? {
        metric(headline.lead).flatMap { metric in
            metric.kind != .distance && metric.difference.map { metric.kind.direction($0) != .same } == true ? metric : nil
        }
    }
}
