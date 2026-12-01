import Foundation
import Insights

enum TodayWorkoutContextBuilder {
    private typealias C = TodayConstants

    static func make(score: Int?, forecast: [HourlyWeather], hour: Int) -> TodayWorkoutContext? {
        let weather = HeatPace.closestIndex(to: hour, in: forecast.map(\.hour)).map { forecast[$0] }
        guard score != nil || weather != nil else { return nil }
        return TodayWorkoutContext(
            readiness: score.map(String.init),
            weatherTitle: weather.map { _ in String(format: C.workoutContextWeatherFormat, hour) },
            weather: weather.map(text)
        )
    }

    private static func text(_ weather: HourlyWeather) -> String {
        let temperature = String(format: C.workoutContextTemperatureFormat, Int(weather.temperature.rounded()))
        guard let dewPoint = weather.dewPoint else { return temperature }
        return String(format: C.workoutContextDewPointFormat, temperature, Int(dewPoint.rounded()))
    }
}
