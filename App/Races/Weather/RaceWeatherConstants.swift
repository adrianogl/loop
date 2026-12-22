import Foundation

enum RaceWeatherConstants {
    static let forecastDaysAhead = 16
    static let typicalYears = 5
    static let timezone = "auto"
    static let forecastTTL: TimeInterval = 3 * 3600
    static let typicalTTL: TimeInterval = 24 * 3600
    static let secondsPerMinute = 60.0
    static let minutesPerHour = 60
    static let timeSeparator: Character = ":"

    static let forecastLabel = "previsão do tempo"
    static let typicalLabel = "média de 5 anos"
    static let hoursFormat = "%dh–%dh"
    static let dewPointFormat = "Orvalho %d °C"
    static let shortDewPointFormat = "orvalho %d °C"
    static let title = "Clima"
    static let temperatureFormat = "%d °C"
    static let headerDewPointFormat = "orvalho %d"
    static let shortSeparator = ", "
    static let separator = " · "
}
