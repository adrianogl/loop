import Foundation
import Insights
import Narrative
import LoopCore

enum MetricValueFormat: Sendable {
    case pace
    case duration
    case number(decimals: Int, unit: String)
}

struct RaceContext: Sendable, Equatable, Codable {
    var countdownDays: Int?
    var priority: String?
}

struct RaceMarker: Sendable, Equatable, Codable {
    let day: Day
    let name: String
}

struct EvolutionOverview: Sendable, Codable {
    let overall: OverallState
    let heatmap: [Day: Double]
    let outlook: RaceOutlook
    let race: RaceContext
    let markers: [RaceMarker]
    let zoneWeeks: [ZoneWeek]
    let records: [PersonalRecord]
}

struct MetricCardData: Sendable, Identifiable, Codable {
    let kind: MetricKind
    let stats: MetricStats
    let chart: MetricChartData
    var monthly: [MonthlyMean] = []
    var garmin: Double? = nil

    var id: MetricKind { kind }
}

struct MetricGroup: Identifiable, Sendable {
    let title: String
    let kinds: [MetricKind]

    var id: String { title }
    var featured: MetricKind? { kinds.count.isMultiple(of: 2) ? nil : kinds.first }
    var pairs: [[MetricKind]] {
        let rest = featured == nil ? kinds : Array(kinds.dropFirst())
        return stride(from: 0, to: rest.count, by: 2).map { Array(rest[$0..<min($0 + 2, rest.count)]) }
    }

    func available(in data: [MetricKind: MetricCardData]) -> MetricGroup? {
        let present = kinds.filter { data[$0]?.stats.current != nil }
        return present.isEmpty ? nil : MetricGroup(title: title, kinds: present)
    }

    static func available(in data: [MetricKind: MetricCardData], loading: Bool) -> [MetricGroup] {
        guard !loading, !data.isEmpty else { return EvolutionConstants.metricGroups }
        return EvolutionConstants.metricGroups.compactMap { $0.available(in: data) }
    }

    static func selected(_ title: String, in groups: [MetricGroup] = EvolutionConstants.metricGroups) -> MetricGroup? {
        groups.first { $0.title == title } ?? groups.first
    }
}

struct IndicatorDumbbellData: Identifiable, Equatable {
    let kind: IndicatorKind
    let name: String
    let then: Double?
    let today: Double?
    let goal: Double?
    let lowerIsBetter: Bool
    let todayText: String
    let windowed: Bool
    let deltaText: String?
    var shortDeltaText: String?
    let trend: IndicatorTrend
    let goalText: String?
    let goalPending: Bool

    var id: IndicatorKind { kind }
}

struct MetricStatCell: Identifiable, Equatable {
    let title: String
    let value: String

    var id: String { title }
}

struct MonthlyMean: Identifiable, Sendable, Codable {
    let date: Date
    let value: Double

    var id: Date { date }
}

extension OverallFacts {
    static var empty: OverallFacts {
        OverallFacts(verdict: .stable, improved: 0, worsened: 0, total: 0, goalGapSeconds: nil, raceDayGapSeconds: nil)
    }
}

struct MetricDetailLoad: Sendable {
    let series: MetricSeries
    let chart: MetricChartData
    let monthly: [MonthlyMean]
    var garmin: GarminPredictionSeries? = nil
    var garminLatest: Double? = nil
}

struct EvolutionLoadKey: Equatable {
    let data: SyncDataToken
    let trainerLoaded: Bool
    let planStart: Day?
}

struct MetricPeriodOption {
    let period: MetricPeriod
    let title: String
    var subtitle: String?

    static func options(planStart: Day?) -> [MetricPeriodOption] {
        let C = EvolutionConstants.self
        let fixed = C.fixedPeriods.map { MetricPeriodOption(period: $0, title: C.periodTitles[$0] ?? "") }
        guard let planStart else { return fixed }
        let plan = MetricPeriodOption(
            period: .plan, title: C.periodTitles[.plan] ?? "", subtitle: String(format: C.planSinceFormat, GoalsChatFacts.shortDay(planStart))
        )
        return [plan] + fixed
    }

    static func available(_ period: MetricPeriod, planStart: Day?) -> MetricPeriod {
        period == .plan && planStart == nil ? EvolutionConstants.defaultPeriod : period
    }
}

enum MetricChartStyle {
    case featured
    case full
}

struct HeatmapCell: Identifiable, Equatable {
    let day: Day
    let kilometers: Double
    let level: Double
    let isFuture: Bool

    var id: Day { day }
}

struct PredictionRecordComparison: Equatable {
    let text: String
    let beats: Bool
}

enum EvolutionTab: String, CaseIterable, Identifiable {
    case summary
    case running
    case achievements
    case strength

    var id: String { rawValue }

    var title: String {
        switch self {
        case .summary: EvolutionText.summaryTab
        case .running: EvolutionText.runningTab
        case .achievements: EvolutionText.achievementsTab
        case .strength: EvolutionText.strengthTab
        }
    }

    static func available(strengthConnected: Bool) -> [EvolutionTab] {
        allCases.filter { $0 != .strength || strengthConnected }
    }

    static func resolved(_ stored: String, strengthConnected: Bool) -> EvolutionTab {
        guard let tab = EvolutionTab(rawValue: stored), available(strengthConnected: strengthConnected).contains(tab) else {
            return .summary
        }
        return tab
    }

    static func stored(_ current: String, opening path: [MetricKind]) -> String {
        path.isEmpty ? current : EvolutionTab.running.rawValue
    }
}
