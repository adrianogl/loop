import Foundation

extension TrainerEngineConstants {
    static let cycleLengths = [8, 12, 16]
    static let cycleDefaultWeeks: [TrainerFocus: Int] = [
        .performance: 12, .volume: 12, .endurance: 12, .speed: 8, .maintenance: 8, .comeback: 8,
    ]
    static let cyclePhases: [Int: (base: Int, build: Int)] = [8: (2, 3), 12: (4, 4), 16: (4, 8)]
    static let cycleStepSmallWeekMeters = 60_000.0
    static let cycleStepSmallMeters = 8_000.0
    static let cycleStepMeters = 9_000.0
    static let cycleStepPerRunMeters = 1_500.0
    static let cycleSteps = 2
    static let cyclePeakShare: [TrainerFocus: Double] = [.performance: 1.18, .volume: 1.25, .endurance: 1.25, .speed: 1.10]
    static let cycleComebackShare = 0.7
    static let cycleLongShare: [TrainerFocus: Double] = [
        .performance: 0.25, .volume: 0.25, .endurance: 0.28, .speed: 0.22, .maintenance: 0.22, .comeback: 0.30,
    ]
    static let cycleMarathonLongShare = 0.28
    static let cycleMarathonLongestShare = 0.33
    static let cycleMarathonFinishLongShare = 0.40
    static let cycleLongestExtraMeters = [1_000.0, 3_000.0, 4_000.0]
    static let cycleLongestShare = 0.30
    static let cycleEnduranceLongestShare = 0.33
    static let cycleShortReferenceWeekMeters = 64_000.0
    static let cycleLongestFoci: Set<TrainerFocus> = [.performance, .volume, .endurance]
    static let cycleMediumLongFoci: Set<TrainerFocus> = [.performance, .volume, .endurance]
    static let cycleStrongLongFoci: Set<TrainerFocus> = [.performance, .endurance]
    static let cycleLongestSlot = 1
    static let cycleStableLightLongShare = 0.875
    static let cycleEasyMinimumSeconds = 45.0 * 60
    static let cycleMediumLongBeforeLongDays = 3
    static let cycleMediumLongLongShare = 0.8
    static let cycleFinishSlot = 2
    static let cycleFinishMeters = [5_000.0, 6_000.0]
    static let cycleFinishLongShare = 0.30
    static let cycleMarathonBlockRepeats = 2
    static let cycleMarathonBlockMinimumMeters = 3_000.0
    static let cycleMarathonBlockMaximumMeters = 7_000.0
    static let cycleMarathonBlockReferenceMeters = 21_000.0
    static let cycleStrongLongEasyDays = 2
    static let cycleFinishBackMisses = 2
    static let cycleThresholdShare = 0.10
    static let cycleThresholdMinimumMeters = 4_000.0
    static let cycleThresholdMaximumMeters = 9_000.0
    static let cycleThresholdSlackMeters = 1_000.0
    static let cycleThresholdSmallShare = 0.8
    static let cycleTempoMaximumMeters = 8_000.0
    static let cycleLongerBlockMeters = [3_000.0, 4_000.0]
    static let cycleRacePaceMeters: [Double] = [5_000, 10_000, 21_097.5, marathonMeters]
    static let cycleRacePaceBlocks: [Double: TrainerQualityBlock] = [
        5_000: TrainerQualityBlock(repeats: 5, meters: 1_000),
        10_000: TrainerQualityBlock(repeats: 8, meters: 1_000),
        21_097.5: TrainerQualityBlock(repeats: 2, meters: 5_000),
        marathonMeters: TrainerQualityBlock(repeats: 1, meters: 10_000),
    ]
    static let cycleRacePaceWeekShare = 0.12
    static let cycleRacePaceMinimumMeters = 1_000.0
    static let cycleShortReps: [TrainerQualityBlock] = [
        TrainerQualityBlock(repeats: 10, meters: 300), TrainerQualityBlock(repeats: 8, meters: 400), TrainerQualityBlock(repeats: 12, meters: 300),
    ]
    static let cycleShortRepsLight = TrainerQualityBlock(repeats: 6, meters: 300)
    static let cycleShortRepsWeekShare = 0.05
    static let cycleShortRepsMinimum = 4
    static let hillEvery = 2
    static let cycleMaintenanceHillEvery = 4
    static let hillSprintRepeats = 6
    static let hillSprintMeters = 100.0
    static let hillRunGapDays = 2
    static let cycleVo2Build: [[TrainerQualityBlock]] = [
        [TrainerQualityBlock(repeats: 5, meters: 1_000)],
        [TrainerQualityBlock(repeats: 2, meters: 1_200), TrainerQualityBlock(repeats: 2, meters: 1_000), TrainerQualityBlock(repeats: 1, meters: 800)],
        [TrainerQualityBlock(repeats: 4, meters: 1_200)],
    ]
    static let cycleVo2Specific: [[TrainerQualityBlock]] = [
        [TrainerQualityBlock(repeats: 5, meters: 1_200)],
        [TrainerQualityBlock(repeats: 6, meters: 1_000)],
        [TrainerQualityBlock(repeats: 5, meters: 1_200)],
    ]
    static let cycleVo2BuildLight = TrainerQualityBlock(repeats: 6, meters: 400)
    static let cycleVo2SpecificLight = TrainerQualityBlock(repeats: 8, meters: 400)
    static let cycleIncreaseDefaultMeters = 5_000.0
    static let cycleIncreasePeakShare = 0.08
    static let cycleMaximumDefaultMeters = 95_000.0
    static let cycleMaximumCeilingMeters = 110_000.0
    static let cycleStartPeakShare = 0.88
    static let cycleOutlookCount = 4
    static let renewalFewerRunsMinimum = 4
    static let cycleRunsShare = 0.9
    static let cycleHeartCostShare = 0.99
    static let cycleHeartMinimumRuns = 3
    static let cycleStartWeeksAhead = 12
}
