import Foundation
import LoopCore

enum PlanBadgesConstants {
    static let longStepKm = 5
    static let longFirstKm = 10
    static let longReachShare = 0.98
    static let strengthMilestones = [4, 8, 12]
    static let streakMilestones = [4, 8, 12]
    static let greatScore = 90
    static let steadyScore = 85
    static let steadyWeeks = 4
    static let finishShare = 0.8
    static let lightCeilingShare = 1.1
    static let goalDistanceTolerance = 0.01
    static let metersPerKilometer = 1_000.0
    static let recordDistances: [Double] = [1_000, 5_000, 10_000, 15_000, 21_097.5, 42_195]
    static let recordDistanceTolerance = 1.0
    static let idSeparator = "-"
    static let farDay = Day(year: 9_999, month: 12, day: 31)
}
