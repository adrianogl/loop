import Foundation
import Storage
import Sync
import LoopCore

enum ScoreReadiness {
    static func pending(_ record: ActivityRecord, now: Date = .now) -> ScorePending? {
        guard ActivityTypeKey.isRun(record.typeKey) else { return nil }
        guard record.fitProcessed else {
            return record.fitTransientFailures < SyncConstants.maxFitTransientFailures ? .workout : nil
        }
        guard ActivityWeatherStore.awaitsWeather(record, now: now), !ActivityWeatherStore.waitIsOver(record, now: now) else { return nil }
        return .weather
    }

    static func scoredWithoutWind(_ record: ActivityRecord, now: Date = .now) -> Bool {
        ActivityTypeKey.isRun(record.typeKey) && record.fitProcessed
            && ActivityWeatherStore.awaitsWeather(record, now: now) && ActivityWeatherStore.waitIsOver(record, now: now)
    }
}
