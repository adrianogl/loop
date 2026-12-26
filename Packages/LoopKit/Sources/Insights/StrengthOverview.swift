import Foundation
import GarminAPI

public enum StrengthOverview {
    public static func isBodyweight(_ exercise: LiveStrengthExercise, keys: Set<String> = []) -> Bool {
        if keys.contains(exercise.loadKey) { return true }
        return [exercise.loadKey, exercise.exerciseKey].compactMap { $0 }.compactMap(StrengthCatalog.exercise).first?.equipment == .bodyweight
    }

    public static func plannedVolume(_ plan: LiveStrengthPlan, bodyweightKeys: Set<String> = []) -> Double? {
        var total = 0.0
        for block in plan.blocks {
            for exercise in block.exercises where exercise.kind == .reps {
                guard let weight = exercise.weight, weight > 0 else {
                    if isBodyweight(exercise, keys: bodyweightKeys) { continue }
                    return nil
                }
                guard let reps = exercise.reps else { return nil }
                total += LiveStrengthReport.volume([LiveStrengthSetResult(reps: reps, weight: weight)], perSide: exercise.perSide) * Double(block.rounds)
            }
        }
        return total > 0 ? total : nil
    }

    public static func doneVolume(
        _ plan: LiveStrengthPlan, done: [String: [LiveStrengthSetResult]], trustsPlannedBodyweight: Bool, bodyweightKeys: Set<String> = []
    ) -> Double? {
        var total = 0.0
        for exercise in plan.blocks.flatMap(\.exercises) where exercise.kind == .reps {
            let sets = done[exercise.id] ?? []
            let isBodyweight = (trustsPlannedBodyweight && exercise.bodyweight) || isBodyweight(exercise, keys: bodyweightKeys)
            for set in sets where (set.weight ?? 0) > 0 || !isBodyweight {
                guard (set.weight ?? 0) > 0 || trustsPlannedBodyweight, set.reps != nil else { return nil }
            }
            total += LiveStrengthReport.volume(sets, perSide: exercise.perSide)
        }
        return total > 0 ? total : nil
    }

    public static func change(_ exercise: LiveStrengthExercise, rounds: Int, done: [LiveStrengthSetResult]) -> LiveStrengthChange {
        LiveStrengthReport.change(exercise, rounds: rounds, done: done)
    }

    public static func fit(_ exercise: LiveStrengthExercise, set: LiveStrengthSetResult) -> StrengthSetFit? {
        switch change(exercise, rounds: 1, done: [set]) {
        case .heavier: return .above
        case .lighter, .fewerReps: return .below
        case .skipped: return nil
        case .asPlanned: break
        }
        let target = exercise.kind == .timed ? exercise.seconds : exercise.reps
        let value = exercise.kind == .timed ? set.seconds : set.reps
        guard let target, let value else { return exercise.weight != nil && set.weight != nil ? .asPlanned : nil }
        if value != target { return value > target ? .above : .below }
        return exercise.weight != nil && set.weight == nil ? nil : .asPlanned
    }

    public static func filled(_ session: LiveStrengthSession) -> [String: [LiveStrengthSetResult]] {
        var filled: [String: [LiveStrengthSetResult]] = [:]
        for exercise in session.plan.blocks.flatMap(\.exercises) {
            guard let sets = session.done[exercise.id], !sets.isEmpty else { continue }
            filled[exercise.id] = LiveStrengthUpload.withInheritedReps(sets, kind: exercise.kind).map { set in
                LiveStrengthSetResult(
                    reps: exercise.kind == .reps ? set.reps ?? exercise.reps : nil,
                    seconds: exercise.kind == .timed ? set.seconds ?? exercise.seconds : nil,
                    weight: set.weight
                )
            }
        }
        return filled
    }

    public static func nextLoads(_ plan: LiveStrengthPlan, done: [String: [LiveStrengthSetResult]]) -> [LiveStrengthNextLoad] {
        var session = LiveStrengthSession(plan: plan)
        session.done = done
        return LiveStrengthReport.nextLoads(session)
    }

    public static func muscles(_ entries: [StrengthMuscleEntry]) -> StrengthMuscleOverview {
        let mapped = entries.map { entry in
            (category: entry.category.map { StrengthOverviewConstants.muscleCategoryAliases[$0] ?? $0 }, sets: entry.sets)
        }
        let sets = StrengthMuscles.sets(mapped).filter { $0.value > 0 }
        let isUnmapped = mapped.map { StrengthMuscles.sets([($0.category, 1)]).isEmpty }
        let unmappedLegs = zip(entries, isUnmapped).filter { entry, unmapped in
            unmapped && entry.catalogId.flatMap(StrengthCatalog.exercise).map { ClaudeStrengthConstants.legPatterns.contains($0.pattern) } == true
        }.reduce(0) { $0 + $1.0.sets }
        return StrengthMuscleOverview(
            totals: sets.map { StrengthMuscleTotal(group: $0.key, sets: $0.value) }
                .sorted { $0.sets == $1.sets ? $0.group.rawValue < $1.group.rawValue : $0.sets > $1.sets },
            levels: sets.mapValues { StrengthMuscles.level($0, scale: .session) },
            sets: entries.reduce(0) { $0 + $1.sets },
            legSets: StrengthMuscles.legSets(mapped) + unmappedLegs,
            unmappedSets: zip(entries, isUnmapped).filter(\.1).reduce(0) { $0 + $1.0.sets }
        )
    }

    public static func assign(_ sets: [StrengthSet], to plan: LiveStrengthPlan, categories: [String: String] = [:]) -> StrengthSetAssignment {
        let queue = plan.blocks.flatMap { block in
            (0..<max(block.rounds, 1)).flatMap { _ in
                block.exercises.map { exercise in
                    let names = [exercise.category, categories[exercise.id]].compactMap { $0 }
                    return StrengthSetSlot(exercise: exercise, categories: Set(names + names.map(StrengthCatalog.garminCategory)))
                }
            }
        }
        var free = Set(queue.indices)
        var pointer = 0
        var result = StrengthSetAssignment(done: [:], unmatched: 0)
        for set in sets {
            let order = Array(queue.indices.filter { $0 >= pointer }) + queue.indices.filter { $0 < pointer }
            let matching = order.filter { matches(set, queue[$0]) }
            let sameKey = matching.filter { hasKey(set, queue[$0]) }
            let open = sameKey.first(where: free.contains) ?? matching.first(where: free.contains)
            guard let index = open ?? sameKey.last ?? matching.last else {
                result.unmatched += 1
                continue
            }
            if open != nil {
                free.remove(index)
                pointer = index + 1
            }
            let exercise = queue[index].exercise
            result.done[exercise.id, default: []].append(LiveStrengthSetResult(
                reps: exercise.kind == .reps ? set.reps : nil,
                seconds: exercise.kind == .timed ? set.seconds.map { Int($0.rounded()) } : nil,
                weight: set.weight
            ))
        }
        return result
    }

    private static func matches(_ set: StrengthSet, _ slot: StrengthSetSlot) -> Bool {
        set.category.map(slot.categories.contains) ?? false
    }

    private static func hasKey(_ set: StrengthSet, _ slot: StrengthSetSlot) -> Bool {
        guard let key = set.exerciseKey else { return false }
        return LiveStrengthUpload.exerciseName(slot.exercise.exerciseKey) == key
    }
}
