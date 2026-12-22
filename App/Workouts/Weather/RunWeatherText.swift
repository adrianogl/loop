import SwiftUI
import LoopCore
import WorkoutAnalysis

enum RunWeatherText {
    private typealias C = RunWeatherBandConstants

    static func title(_ weather: RunWeather) -> String? {
        let dew = weather.dewPoint.map { String(format: C.dewPointFormat, Int($0.rounded())) }
        let muggy = (weather.dewPoint ?? -.infinity) >= C.muggyDewPoint ? C.muggy : nil
        let parts = [dew, muggy, weather.isSunny ? C.sunny : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: C.separator)
    }

    static func degrees(_ weather: RunWeather) -> String {
        String(format: C.degreeFormat, Int(weather.temperature.rounded()))
    }

    static func line(_ weather: RunWeather) -> String {
        let temperature = String(format: C.lineDegreeFormat, Int(weather.temperature.rounded()))
        guard let summary = summary(weather) else { return temperature + C.sentenceEnd }
        return temperature + C.lineSeparator + summary.prefix(1).lowercased() + summary.dropFirst()
    }

    static func summary(_ weather: RunWeather) -> String? {
        var sentences = [opening(weather)].compactMap { $0 }
        if let speed = weather.windSpeed, let from = weather.windFrom, speed * C.kmhPerMs >= C.windShownKmh {
            sentences.append(String(format: C.windFormat, Int((speed * C.kmhPerMs).rounded()), compass(from)))
        }
        return sentences.isEmpty ? nil : sentences.joined(separator: " ")
    }

    private static func opening(_ weather: RunWeather) -> String? {
        guard let dewPoint = weather.dewPoint else { return weather.isSunny ? C.sunnyOpening : nil }
        let text = String(format: dewPoint >= C.muggyDewPoint ? C.muggyOpeningFormat : C.dewOpeningFormat, Int(dewPoint.rounded()))
        return text + (weather.isSunny ? C.sunnySuffix : "") + C.sentenceEnd
    }

    static func compass(_ degrees: Double) -> String {
        let index = Int(((degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / C.compassSector).rounded()) % C.compass.count
        return C.compass[index]
    }
}
