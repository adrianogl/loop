import Foundation
import GarminAPI
import Insights
import MFIT
import Observation

@MainActor @Observable final class StrengthSetsModel {
    private(set) var state = StrengthSetsState.loading
    @ObservationIgnored private let store: StrengthSetsStore

    init(store: StrengthSetsStore = StrengthSetsStore()) {
        self.store = store
    }

    static func record(_ snapshot: StrengthLiveSnapshot?, activityId: Int64) -> StrengthSetsRecord? {
        guard let snapshot, let finish = snapshot.finish, finish.saved, finish.activityId == activityId else { return nil }
        let done = StrengthOverview.filled(snapshot.session)
        guard !done.isEmpty else { return nil }
        var plan = snapshot.session.plan
        for block in plan.blocks.indices {
            for exercise in plan.blocks[block].exercises.indices { plan.blocks[block].exercises[exercise].last = [] }
        }
        return StrengthSetsRecord(activityId: activityId, origin: .live, plan: plan, done: done)
    }

    static func record(_ sets: [StrengthSet], activityId: Int64, plan: LiveStrengthPlan, blocks: [StrengthBlock]) -> StrengthSetsRecord? {
        guard !sets.isEmpty else { return nil }
        let result = StrengthOverview.assign(sets, to: plan, categories: StrengthPageBuilder.categories(blocks, plan: plan))
        guard !result.done.isEmpty else { return nil }
        return StrengthSetsRecord(activityId: activityId, origin: .garmin, plan: plan, done: result.done, unmatched: result.unmatched)
    }

    func showStored(activityId: Int64, live: StrengthLiveSnapshot?) {
        if let record = Self.record(live, activityId: activityId) {
            store.save(record)
            state = .recorded(record)
        } else if let stored = store.record(activityId: activityId) {
            state = .recorded(stored)
        }
    }

    func load(activityId: Int64, workout: StrengthWorkout?, live: StrengthLiveSnapshot?, client: GarminAccountClient?) async {
        showStored(activityId: activityId, live: live)
        let stored = state.record
        if stored?.origin == .live { return }
        guard activityId > 0, let workout else {
            if stored == nil { state = .none }
            return
        }
        let plan = stored?.plan ?? StrengthPageBuilder.plan(workout)
        guard let client, let sets = try? await ExerciseSets.fetch(client: client, activityId: activityId) else {
            if stored == nil { state = .failed }
            return
        }
        if let record = Self.record(sets, activityId: activityId, plan: plan, blocks: workout.blocks) {
            store.save(record)
            state = .recorded(record)
        } else if stored == nil {
            state = .none
        }
    }
}
