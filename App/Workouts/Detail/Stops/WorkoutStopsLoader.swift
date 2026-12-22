import FITReader
import Foundation
import GarminAPI
import LoopCore
import Metrics
import Storage
import SwiftData
import WorkoutAnalysis

enum WorkoutStopsLoader {
    private typealias C = RouteStopsConstants

    static func load(activityId: Int64, container: ModelContainer) async -> [WorkoutStop] {
        await Task.detached(priority: .userInitiated) { stops(activityId: activityId, container: container) }.value
    }

    private nonisolated static func stops(activityId: Int64, container: ModelContainer) -> [WorkoutStop] {
        let context = ModelContext(container)
        var descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.activityId == activityId })
        descriptor.fetchLimit = 1
        guard let record = try? context.fetch(descriptor).first, let pauses = runContinuity(SampleStore.samples(record))?.pauses, !pauses.isEmpty else { return [] }
        let structure = record.structureData.flatMap { try? JSONDecoder().decode(WorkoutStructure.self, from: $0) }
        let places = otherPlaces(record, context: context)
        let map = CrossingMapStore.points()
        return WorkoutStops.list(
            pauses, structure: structure,
            isCrossing: { StopCrossings.isNearMapCrossing($0, map: map) },
            isHabitual: { StopCrossings.isRepeated($0, activityId: activityId, places: places) }
        )
    }

    private nonisolated static func otherPlaces(_ record: ActivityRecord, context: ModelContext) -> [StopPlace] {
        let to = record.start
        let from = to.addingTimeInterval(-Double(TrainerConstants.deepAnalysisDays) * WorkoutDetailConstants.secondsPerDay)
        let recent = (try? context.fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= from && $0.start < to }))) ?? []
        return recent
            .filter { ActivityTypeKey.isRun($0.typeKey) }
            .flatMap { StopCrossings.places(runContinuity(SampleStore.samples($0))?.pauses ?? [], activityId: $0.activityId) }
    }
}
