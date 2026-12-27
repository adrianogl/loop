import Foundation

extension TrainerEngineConstants {
    static let comebackMinimumEmptyWeeks = 2
    static let comebackStartShare = 0.6
    static let comebackDurations: [(upTo: Int, weeks: Int)] = [(2, 3), (6, 5)]
    static let comebackLongestDuration = 8
    static let comebackLimitBlocks = 2
    static let comebackLongWindowDays = 30
    static let comebackLongGrowth = 1.1
    static let comebackLongShare = 0.6
}
