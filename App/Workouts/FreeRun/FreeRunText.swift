import Foundation
import WorkoutAnalysis

enum FreeRunText {
    private typealias C = FreeRunConstants

    static func headline(meters: Double?, seconds: Double?, heartRate: Double?, efficiency: FreeRunEfficiency?) -> FreeRunHeadline? {
        guard let meters, meters > 0, let seconds, seconds > 0 else { return nil }
        let kilometers = meters / WorkoutConstants.metersPerKilometer
        let primary = String(format: C.headlineFormat, TodayText.decimal(kilometers, fractionDigits: 1), WorkoutFormat.clock(seconds / kilometers))
        return FreeRunHeadline(primary: primary, secondary: efficiency.map(heartRateLine) ?? heartRate.map { String(format: C.averageHeartRateFormat, Int($0.rounded())) })
    }

    static func heartRateLine(_ efficiency: FreeRunEfficiency) -> String {
        let delta = efficiency.heartRateDelta
        if delta == 0 { return C.heartRateSame }
        return String(format: delta > 0 ? C.heartRateAboveFormat : C.heartRateBelowFormat, abs(delta))
    }

    static func trend(_ efficiency: FreeRunEfficiency) -> String {
        switch efficiency.trend {
        case .moreEfficient: String(format: C.moreEfficientFormat, efficiency.percent)
        case .lessEfficient: String(format: C.lessEfficientFormat, efficiency.percent)
        case .stable: C.stable
        }
    }

    static func lanes(_ efficiency: FreeRunEfficiency?) -> [FreeRunLane] {
        guard let efficiency else { return [] }
        return [
            FreeRunLane(title: C.efficiencyTitle, detail: comparisonDetail(efficiency), value: trend(efficiency), isNumber: false),
            FreeRunLane(title: C.heartRateTitle, detail: referenceDetail(efficiency), value: "\(efficiency.heartRate)", isNumber: true),
        ]
    }

    static func comparisonDetail(_ efficiency: FreeRunEfficiency) -> String {
        let range = distanceRange(efficiency)
        return efficiency.comparisons == 1
            ? String(format: C.oneComparisonFormat, range, Int(WorkoutDetailConstants.similarRunWindowDays))
            : String(format: C.comparisonsFormat, efficiency.comparisons, range, Int(WorkoutDetailConstants.similarRunWindowDays))
    }

    private static func referenceDetail(_ efficiency: FreeRunEfficiency) -> String {
        efficiency.comparisons == 1
            ? String(format: C.oneReferenceFormat, efficiency.expectedHeartRate)
            : String(format: C.referencesFormat, efficiency.comparisons, efficiency.expectedHeartRate)
    }

    private static func distanceRange(_ efficiency: FreeRunEfficiency) -> String {
        let shortest = Int((efficiency.shortestMeters / WorkoutConstants.metersPerKilometer).rounded())
        let longest = Int((efficiency.longestMeters / WorkoutConstants.metersPerKilometer).rounded())
        return shortest == longest ? String(format: C.distanceSingleFormat, shortest) : String(format: C.distanceRangeFormat, shortest, longest)
    }
}
