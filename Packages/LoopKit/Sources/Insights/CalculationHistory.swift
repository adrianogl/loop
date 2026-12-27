import LoopCore
import Metrics
import Reports

public enum CalculationHistory {
    private typealias C = InsightsConstants

    public static func predictionStart(on day: Day) -> Day {
        day.adding(days: -C.raceEffortWindowDays)
    }

    public static func indicatorStart(_ kind: IndicatorKind, on day: Day) -> Day? {
        switch kind {
        case .racePrediction: predictionStart(on: day)
        case .vo2max, .fitness: nil
        case .zone2Pace: windowStart(C.paceWindowDays, endingOn: day)
        case .thresholdPace: trainingHistoryStart(on: day)
        case .monthlyVolume: windowStart(C.volumeWindowDays, endingOn: day)
        }
    }

    public static func metricStart(_ kind: MetricKind, from first: Day) -> Day? {
        switch kind {
        case .vo2max, .fitness: nil
        case .prediction1k, .prediction3k, .prediction5k, .prediction10k, .predictionHalf, .predictionFull: predictionStart(on: first)
        case .monthlyVolume: windowStart(C.volumeWindowDays, endingOn: first)
        case .loadFocus, .zoneDistribution: windowStart(C.focusWindowDays, endingOn: first)
        case .thresholdPace: trainingHistoryStart(on: first)
        case .zone2Pace, .durability, .hillStrength, .cadence, .groundContact, .verticalOscillation:
            windowStart(C.runTrendDays, endingOn: first)
        case .restingHeartRate, .hrv, .sleep, .bodyBattery: windowStart(C.movingAverageDays, endingOn: first)
        case .thresholdHeartRate: first
        }
    }

    public static func previousZonesStart(windowStart: Day, today: Day) -> Day {
        windowStart.adding(days: -(windowStart.days(until: today) + 1))
    }

    public static func readinessLoad(from first: Day, to last: Day) -> ClosedRange<Day> {
        first.adding(days: -LoadConstants.chronicDays)...last.adding(days: -1)
    }

    static func windowStart(_ days: Int, endingOn day: Day) -> Day {
        day.adding(days: 1 - days)
    }
}
