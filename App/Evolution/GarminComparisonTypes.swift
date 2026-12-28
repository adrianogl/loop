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
