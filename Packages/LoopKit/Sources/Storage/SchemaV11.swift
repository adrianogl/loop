import Foundation
import SwiftData

public enum SchemaV11: VersionedSchema {
    public static let versionIdentifier = Schema.Version(11, 0, 0)

    public static var models: [any PersistentModel.Type] {
        [
            SchemaV11.DailyRecord.self,
            SchemaV11.ActivityRecord.self,
            SchemaV11.RaceRecord.self,
            SchemaV11.SyncState.self,
            SchemaV11.HeartRateZonesRecord.self,
            SchemaV11.ThresholdHistoryRecord.self,
            SchemaV11.RaceDecisionRecord.self,
            SchemaV11.GoalRecord.self,
        ]
    }
}
