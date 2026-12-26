import LoopCore
import Storage

enum DetailedNarrativePrivacy {
    static func canSend(_ activityId: Int64) -> Bool {
        !HealthActivityId.isHealth(activityId) && !StravaActivityId.isStrava(activityId)
    }

    static func canSendDailyScores(watch: WatchKind?, activityIds: [Int64]) -> Bool {
        watch == .garmin && !activityIds.contains(where: HealthActivityId.isHealth)
    }

    static func canSendReadiness(_ daily: DailyRecord) -> Bool {
        daily.stressAvg != nil || daily.bodyBatteryMin != nil || daily.bodyBatteryMax != nil
    }

    static func canCompare(watch: WatchKind?, activityIds: [Int64]) -> Bool {
        watch == .garmin && activityIds.allSatisfy(canSend)
    }
}
