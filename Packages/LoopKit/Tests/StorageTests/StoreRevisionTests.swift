import Foundation
import SwiftData
import Testing
@testable import Storage

@Suite struct StoreRevisionTests {
    @Test func savingABackgroundContextChangesTheRevision() throws {
        let container = try TrainingSchema.container(inMemory: true)
        let before = StoreRevision.current
        let context = ModelContext(container)
        context.insert(ActivityRecord(activityId: 7, typeKey: "running", name: "Corrida", start: Date(timeIntervalSince1970: 1_000)))
        try context.save()
        #expect(StoreRevision.current > before)
    }
}
