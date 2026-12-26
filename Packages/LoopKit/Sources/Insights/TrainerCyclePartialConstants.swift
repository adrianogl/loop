import Foundation

extension TrainerEngineConstants {
    static let cyclePartialEvery = 4
    static let cycleFocusChangeMinimumWeek = 8
    static let cycleStalledFoci: Set<TrainerFocus> = [.endurance, .speed]
    static let cycleRenewalSuggestionFoci: Set<TrainerFocus> = [.volume, .endurance, .speed, .maintenance]
    static let cycleQualityOnTargetShare = 0.9
}
