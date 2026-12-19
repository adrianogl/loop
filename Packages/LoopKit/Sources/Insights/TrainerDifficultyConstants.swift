import Foundation

enum TrainerDifficultyConstants {
    static let zoneWeights: [Double] = [1, 2, 3, 4, 5]
    static let untargetedZone = 1
    static let referencePercentile = 0.95
    static let runWindowDays = 90
    static let referenceWeeks = 13
    static let averageWeeks = 8
    static let minimumRuns = 10
    static let minimumWeeks = 4
    static let scale = 10.0
    static let lowestScore = 1
    static let highestScore = 10
    static let lightMax = 3
    static let moderateMax = 6
    static let hardMax = 8
    static let reasonGap = 2
    static let secondsPerMinute = 60.0
    static let daysPerWeek = 7
}
