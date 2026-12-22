enum SessionEffortReviewConstants {
    static let shortRepeatMaximumSeconds = 120.0
    static let continuousMinimumMeters = AnalysisConstants.splitBlockMinimumDistance
    static let heartRateSkippedMeters = AnalysisConstants.metersPerKilometer
    static let paceNoticeable = AnalysisConstants.elevationEffectSeconds
    static let paceClear = AnalysisConstants.steadyPaceSpread
    static let heartRateNoticeable = AnalysisConstants.heartRateRiseMinimum
    static let maximumGroups = 4
    static let paceOnlyZone = 5
    static let openSizeStep = 100.0
    static let sampleGapCap = AnalysisConstants.pauseGapSeconds
}
