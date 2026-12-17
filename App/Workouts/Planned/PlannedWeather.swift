import Foundation

enum PlannedWeather {
    private typealias C = PlannedExtrasConstants

    static func rounded(_ value: Double) -> String {
        String(format: "%.1f", (value * C.coordinateScale).rounded() / C.coordinateScale)
    }
}
