import Metrics
import LoopCore

struct RaceOutlookKey: Hashable, Sendable {
    let distance: Double
    let goalSeconds: Double?
    let efforts: [Effort]
    let today: Day
}

public struct RaceOutlook: Sendable {
    public var distance: Double
    public var label: String
    public var today: Double?
    public var yearAgo: Double?
    public var series: [(Day, Double)]
    public var goalSeconds: Double?
    public var assessment: GoalAssessment?

    public init(
        distance: Double,
        label: String,
        today: Double?,
        yearAgo: Double?,
        series: [(Day, Double)],
        goalSeconds: Double?,
        assessment: GoalAssessment?
    ) {
        self.distance = distance
        self.label = label
        self.today = today
        self.yearAgo = yearAgo
        self.series = series
        self.goalSeconds = goalSeconds
        self.assessment = assessment
    }
}

public enum StrategyTargetSource: Sendable, Hashable, Codable {
    case todayPrediction
    case goal
    case frozen
}

public struct StrategyTarget: Sendable, Equatable, Codable {
    public var seconds: Double
    public var source: StrategyTargetSource
    public var frozenOn: Day?

    public init(seconds: Double, source: StrategyTargetSource, frozenOn: Day?) {
        self.seconds = seconds
        self.source = source
        self.frozenOn = frozenOn
    }
}

extension RaceOutlook: Codable {
    private enum CodingKeys: String, CodingKey {
        case distance, label, today, yearAgo, series, goalSeconds, assessment
    }

    private struct SeriesPoint: Codable {
        let day: Day
        let value: Double
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            distance: try container.decode(Double.self, forKey: .distance),
            label: try container.decode(String.self, forKey: .label),
            today: try container.decodeIfPresent(Double.self, forKey: .today),
            yearAgo: try container.decodeIfPresent(Double.self, forKey: .yearAgo),
            series: try container.decode([SeriesPoint].self, forKey: .series).map { ($0.day, $0.value) },
            goalSeconds: try container.decodeIfPresent(Double.self, forKey: .goalSeconds),
            assessment: try container.decodeIfPresent(GoalAssessment.self, forKey: .assessment)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(distance, forKey: .distance)
        try container.encode(label, forKey: .label)
        try container.encode(today, forKey: .today)
        try container.encode(yearAgo, forKey: .yearAgo)
        try container.encode(series.map { SeriesPoint(day: $0.0, value: $0.1) }, forKey: .series)
        try container.encode(goalSeconds, forKey: .goalSeconds)
        try container.encode(assessment, forKey: .assessment)
    }
}
