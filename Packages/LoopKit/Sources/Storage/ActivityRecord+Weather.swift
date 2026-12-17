import Foundation
import LoopCore

extension ActivityRecord {
    public var runWeather: RunWeather? {
        weatherTemperature.map {
            RunWeather(temperature: $0, dewPoint: weatherDewPoint, windSpeed: weatherWindSpeed, windFrom: weatherWindFrom, radiation: weatherRadiation)
        }
    }
}
