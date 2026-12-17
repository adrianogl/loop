import Foundation

public enum WeatherAdjustment {
    private typealias C = RunWeatherConstants

    public static func windCost(headwind: Double) -> Double {
        headwind >= 0 ? C.headwindCost * headwind * headwind : -C.headwindCost * C.tailwindShare * headwind * headwind
    }

    public static func headwind(windSpeed: Double, windFrom: Double, heading: Double) -> Double {
        windSpeed * C.windHeightFactor * cos((windFrom - heading) * .pi / 180)
    }

    public static func mildSpeed(_ speed: Double, factor: Double?) -> Double {
        speed * (1 + (factor ?? 0))
    }
}
