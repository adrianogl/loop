import Foundation
import LoopCore

struct ForecastReference: Equatable {
    var isRace = false
    var caption: String?
    var target: Double?
    var record: Double?
}

struct ForecastChartData: Sendable {
    let label: String
    let today: Double
    var loop: [ChartPoint]
    var races: [ChartPoint] = []
    var garmin: [ChartPoint] = []
    var loopLastYear: [ChartPoint] = []
    var garminLastYear: [ChartPoint] = []
}

struct ForecastSelection: Equatable {
    let date: Date
    let loop: Double?
    let garmin: Double?
    let loopLastYear: Double?
    let garminLastYear: Double?
}

struct ForecastLane: Identifiable, Equatable {
    let title: String
    let value: String
    let style: ForecastLaneStyle

    var id: String { title }
}

enum ForecastLaneStyle {
    case number
    case phrase
    case record
    case missing
}

struct RaceForecastLoad: Sendable {
    let chart: ForecastChartData
    let change: Double?
}
