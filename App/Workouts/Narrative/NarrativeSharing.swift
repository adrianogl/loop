import Foundation
import LoopCore
import Storage
import SwiftData

enum NarrativeSharing {
    static func history(container: ModelContainer, watch: WatchKind?) -> SharedHistory? {
        let context = ModelContext(container)
        var activities = FetchDescriptor<ActivityRecord>()
        activities.propertiesToFetch = [\.activityId, \.start, \.localDay]
        var days = FetchDescriptor<DailyRecord>()
        days.propertiesToFetch = [\.day, \.stressAvg, \.bodyBatteryMin, \.bodyBatteryMax]
        guard let records = try? context.fetch(activities), let daily = try? context.fetch(days) else { return nil }
        return history(records: records, daily: daily, watch: watch)
    }

    static func history(records: [ActivityRecord], daily: [DailyRecord], watch: WatchKind?) -> SharedHistory {
        SharedHistory(
            localRuns: records.filter { !DetailedNarrativePrivacy.canSend($0.activityId) }.flatMap { record in
                [Day.today(now: record.start), record.localDay.flatMap(Day.init(iso:))].compactMap { $0 }
            },
            nights: daily.reduce(into: [:]) { result, record in
                if let day = Day(iso: record.day) { result[day] = watch == .garmin && DetailedNarrativePrivacy.canSendReadiness(record) }
            },
            scores: DetailedNarrativePrivacy.canCompare(watch: watch, activityIds: records.map(\.activityId))
        )
    }
}
