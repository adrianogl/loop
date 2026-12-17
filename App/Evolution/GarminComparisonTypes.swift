import Foundation

struct GarminTodayComparison: Equatable {
    let loop: String
    let garmin: String
    let gap: String
    let caption: String
}

struct GarminLastYearValues: Equatable {
    let loop: String?
    let garmin: String?
}

struct MetricChartSelection: Equatable {
    let date: Date
    let loop: Double?
    let garmin: Double?
    let loopLastYear: Double?
    let garminLastYear: Double?
}
