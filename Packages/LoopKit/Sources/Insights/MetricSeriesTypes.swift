import LoopCore
import Metrics

public enum MetricKind: String, CaseIterable, Sendable, Codable {
    case vo2max, zone2Pace, fitness, monthlyVolume, loadFocus, thresholdPace, thresholdHeartRate
    case prediction1k, prediction3k, prediction5k, prediction10k, predictionHalf, predictionFull
    case durability, hillStrength, cadence, groundContact, verticalOscillation
    case restingHeartRate, hrv, sleep, bodyBattery, zoneDistribution

    public static let predictionKinds: [MetricKind] = [.prediction1k, .prediction3k, .prediction5k, .prediction10k, .predictionHalf, .predictionFull]
}

public enum MetricPeriod: String, CaseIterable, Sendable, Codable {
    case sixMonths, oneYear, twoYears, all, plan

    var days: Int? {
        InsightsConstants.periodDays[self]
    }

    public func windowStart(today: Day, planStart: Day?) -> Day? {
        guard self == .plan else { return days.map { today.adding(days: 1 - $0) } }
        guard let planStart else { return Self.sixMonths.windowStart(today: today, planStart: nil) }
        return min(planStart, today)
    }

    public func comparisonDay(today: Day, planStart: Day?, firstRun: Day?) -> Day {
        if let start = windowStart(today: today, planStart: planStart) { return start }
        return firstRun.map { min($0.adding(days: InsightsConstants.volumeWindowDays), today) } ?? today
    }
}

public struct MetricStats: Sendable, Equatable, Codable {
    public var current: Double?
    public var average: Double?
    public var minimum: Double?
    public var maximum: Double?
    public var change: Double?

    public init(current: Double?, average: Double?, minimum: Double?, maximum: Double?, change: Double?) {
        self.current = current
        self.average = average
        self.minimum = minimum
        self.maximum = maximum
        self.change = change
    }
}

public enum MetricTrendRule: Sendable, Equatable {
    case runs, threshold, daily, rolling
}

public struct MetricSeries: Sendable {
    public var kind: MetricKind
    public var points: [(Day, Double)]
    public var trend: [(Day, Double)]
    public var trendRule: MetricTrendRule
    public var normalBand: ClosedRange<Double>?
    public var stats: MetricStats
    public var monthly: [(Day, Double)]
    public var lastYear: [(Day, Double)]
    public var reading: String
    public var events: [PredictionEvent]

    public init(
        kind: MetricKind,
        points: [(Day, Double)],
        trend: [(Day, Double)],
        trendRule: MetricTrendRule = .rolling,
        normalBand: ClosedRange<Double>?,
        stats: MetricStats,
        monthly: [(Day, Double)],
        lastYear: [(Day, Double)],
        reading: String,
        events: [PredictionEvent] = []
    ) {
        self.kind = kind
        self.points = points
        self.trend = trend
        self.trendRule = trendRule
        self.normalBand = normalBand
        self.stats = stats
        self.monthly = monthly
        self.lastYear = lastYear
        self.reading = reading
        self.events = events
    }
}

enum MetricFormat {
    case pace
    case duration
    case number(decimals: Int, unit: String)
}

struct RawMetric {
    var values: [(Day, Double)]
    var normalBand: ClosedRange<Double>?
    var trendRule = MetricTrendRule.rolling
    var trendSource: [(Day, Double)]?
    var events: [PredictionEvent] = []
}
