import Foundation
import WorkoutAnalysis

enum RaceWeatherText {
    private typealias C = RaceWeatherConstants

    static let title = C.title

    static func context(_ reading: RaceWeatherReading) -> String {
        [
            reading.weather.dewPoint.map { String(format: C.dewPointFormat, Int($0.rounded())) },
            String(format: C.hoursFormat, reading.startHour, reading.endHour),
            reading.source == .forecast ? C.forecastLabel : C.typicalLabel,
        ].compactMap { $0 }.joined(separator: C.separator)
    }

    static func short(_ reading: RaceWeatherReading) -> String {
        [
            reading.weather.dewPoint.map { String(format: C.shortDewPointFormat, Int($0.rounded())) },
            String(format: C.hoursFormat, reading.startHour, reading.endHour),
        ].compactMap { $0 }.joined(separator: C.shortSeparator)
    }

    static func temperature(_ reading: RaceWeatherReading) -> String {
        String(format: C.temperatureFormat, Int(reading.weather.temperature.rounded()))
    }

    static func header(_ reading: RaceWeatherReading) -> String {
        [
            temperature(reading),
            reading.weather.dewPoint.map { String(format: C.headerDewPointFormat, Int($0.rounded())) },
        ].compactMap { $0 }.joined(separator: C.shortSeparator)
    }
}
