import Foundation
import TrainingCore

public enum HeatPace {
    public static func offset(_ meanPace: Double, share: Double) -> Int {
        let seconds = Int((share * meanPace).rounded())
        return seconds < RunWeatherConstants.minimumHeatSeconds ? 0 : seconds
    }

    public static func weather(
        at hour: Int, in hours: [(hour: Int, temperature: Double, dewPoint: Double?)]
    ) -> (temperature: Double, dewPoint: Double?)? {
        closestIndex(to: hour, in: hours.map(\.hour)).map { (hours[$0].temperature, hours[$0].dewPoint) }
    }

    public static func closestIndex(to hour: Int, in hours: [Int]) -> Int? {
        hours.indices.min { lhs, rhs in
            let left = abs(hours[lhs] - hour)
            let right = abs(hours[rhs] - hour)
            return left != right ? left < right : hours[lhs] < hours[rhs]
        }
    }
}
