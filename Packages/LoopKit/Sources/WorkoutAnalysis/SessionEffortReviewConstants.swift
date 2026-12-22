enum SessionEffortReviewConstants {
    static let shortRepeatMaximumSeconds = 120.0
    static let continuousMinimumMeters = AnalysisConstants.splitBlockMinimumDistance
    static let heartRateSkippedMeters = AnalysisConstants.metersPerKilometer
    static let paceNoticeable = AnalysisConstants.elevationEffectSeconds
    static let paceClear = AnalysisConstants.steadyPaceSpread
    static let heartRateNoticeable = AnalysisConstants.heartRateRiseMinimum
    static let maximumGroups = 4
    static let paceOnlyZone = 5
    static let paceWindowMeters = 500.0
    static let paceStepMeters = 100.0
    static let wholeKilometerTolerance = AnalysisConstants.kilometerLapTolerance
    static let paceTraceMinimumMeters = AnalysisConstants.splitBlockMinimumDistance
    static let openSizeStep = 100.0
    static let sampleGapCap = AnalysisConstants.pauseGapSeconds
}
