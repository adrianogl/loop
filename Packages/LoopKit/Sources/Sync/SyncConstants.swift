import Foundation
import os
import Metrics

public enum SyncConstants {
    static let externalMatchWindow: TimeInterval = 15 * 60
    static let externalDistanceTolerance = 0.1
    static let fitLogger = Logger(subsystem: "loop", category: "FIT")
    static let timingLogger = Logger(subsystem: "loop", category: "SyncTiming")
    static let secondsPerDay: TimeInterval = 86_400
    public static let fitThresholdSport = "fit"
    static let thresholdZonesVersionSport = "zones-version"
    static let thresholdZonesVersion = 4
    public static let thresholdEstimateSport = "estimate"
    public static let maxHeartRateSport = "max"
    static let thresholdEstimateRuns = 4
    static let maxHeartRateWindowDays = 365
    static let dailySummaryWindowDays = 180
    static let hrvWindowDays = 180
    static let sleepWindowDays = 28
    static let bodyBatteryWindowDays = 28
    static let bodyBatteryRereadDays = 180
    static let activityPageSize = 50
    static let lightActivityPageSize = 10
    static let incrementalOverlapDays = 3
    static let morningDaysBack = 1
    static let incrementalActivityOverlap: TimeInterval = 3 * 86_400
    static let chronicLoadDays = LoadConstants.chronicDays
    static let readinessVersion = 2
    static let backgroundFitLimit = 3
    public static let maxFitTransientFailures = 5
    static let reprocessWindowDays = 120.0
    static let defaultZonesSport = "DEFAULT"
    static let runningZonesSport = "running"
    public static let backgroundThresholdRefreshLimit = 50
    static let missingFITStatuses: Set<Int> = [404, 410]

    static let progressAfterCleanup = 0.05
    static let progressAfterZones = 0.1
    static let progressAfterDaily = 0.5
    static let progressAfterActivities = 0.7
    static let progressAfterFIT = 0.9
    static let progressAfterDerived = 0.95
}
