import Foundation

enum PlanStreakConstants {
    static let daysPerWeek = TrainerEngineConstants.daysPerWeek
    static let volumeShare = 0.8
    static let strengthShare = 0.5
    static let executionWeight = 0.40
    static let volumeWeight = 0.25
    static let strengthWeight = 0.20
    static let sleepWeight = 0.15
    static let sleepBaselineDays = TrainerEngineConstants.signalBaselineDays
    static let sleepMinimumBaselineDays = TrainerEngineConstants.signalMinimumBaselineDays
    static let sleepMinimumWeekDays = 3
    static let sleepMargin = TrainerEngineConstants.signalSleepMargin
    static let sleepMarginPoints = 50.0
    static let fullScore = 100.0
    static let metersPerKilometer = 1_000.0
    static let historyWeeks = 5
    static let aboveExpectedMinimumWeeks = 2
    static let aboveExpectedMargin = 10.0
}
