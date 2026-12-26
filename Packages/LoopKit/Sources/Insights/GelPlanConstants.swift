import Foundation

enum GelPlanConstants {
    static let minimumMinutes = 75.0
    static let earliestMinutes = 30.0
    static let lastWindowMinutes = 15.0
    static let targetGramsPerHour = 50.0
    static let minimumGramsPerHour = 30.0
    static let maximumGramsPerHour = 60.0
    static let intervalStepMinutes = 5.0
    static let gramsPerGel = 15...50
    static let defaultGramsPerGel = 20
    static let pauseReachMeters = 2_000.0
    static let metersPerKilometer = 1_000.0
    static let secondsPerMinute = 60.0
    static let minutesPerHour = 60.0
    static let matchTolerance = 1.0
    static let roundingTolerance = 1e-6
}
