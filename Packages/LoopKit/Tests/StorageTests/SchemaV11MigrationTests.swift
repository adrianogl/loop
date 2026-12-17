import Foundation
import SwiftData
import Testing
@testable import Storage

@Suite struct SchemaV11MigrationTests {
    @Test func v11StoreOpensAsV12WithGarminPredictions() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "store.sqlite")

        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV11.self),
                configurations: ModelConfiguration(url: url, cloudKitDatabase: .none)
            )
            let context = ModelContext(container)
            let record = SchemaV11.ActivityRecord(activityId: 9, typeKey: "running", name: "Ritmo 5 km")
            record.bestEffortsVersion = 3
            context.insert(record)
            try context.save()
        }

        let context = ModelContext(try TrainingSchema.container(url: url))
        let activity = try #require(try context.fetch(FetchDescriptor<ActivityRecord>()).first)
        #expect(activity.bestEffortsVersion == 3)
        #expect(try context.fetch(FetchDescriptor<GarminRacePredictionRecord>()).isEmpty)
        context.insert(GarminRacePredictionRecord(day: "2026-01-01", time5K: 1_200))
        try context.save()
        #expect(try context.fetch(FetchDescriptor<GarminRacePredictionRecord>()).first?.time5K == 1_200)
    }
}
