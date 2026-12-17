import Foundation
import LoopCore

enum RaceWeatherSource: String, Equatable, Sendable, Codable {
    case forecast, typical
}

struct RaceWeatherReading: Equatable, Sendable, Codable {
    let weather: RunWeather
    let source: RaceWeatherSource
    let startHour: Int
    let endHour: Int
}

struct RaceWeatherKey: Hashable, Sendable {
    let latitude: String
    let longitude: String
    let day: Day
    let startMinutes: Int
    let durationMinutes: Int
}
