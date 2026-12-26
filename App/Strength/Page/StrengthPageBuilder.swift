import Foundation
import GarminAPI
import Insights
import LoopCore
import MFIT

enum StrengthPageBuilder {
    private typealias T = StrengthPageText
    private typealias C = StrengthPageConstants

    static func plan(_ workout: StrengthWorkout) -> LiveStrengthPlan {
        LiveStrengthPlans.from(mfit: workout, reader: LiveStrengthMFITReader(loadKey: MFITParser.exerciseKey, target: MFITParser.target))
    }

    static func categories(_ blocks: [StrengthBlock], plan: LiveStrengthPlan) -> [String: String] {
        var result: [String: String] = [:]
        for (block, planned) in zip(matching(blocks, plan: plan), plan.blocks) {
            for (exercise, target) in zip(block.exercises, planned.exercises) { result[target.id] = exercise.category }
        }
        return result
    }

    static func predictedMinutes(_ plan: LiveStrengthPlan) -> Int? {
        let exercises = plan.blocks.flatMap { block in
            block.exercises.enumerated().map { index, exercise in
                PlannedStrengthExercise(
                    description: exercise.name, category: exercise.category ?? "", exerciseName: nil, sets: max(block.rounds, 1), reps: exercise.reps,
                    seconds: exercise.seconds, restSeconds: index == block.exercises.count - 1 ? block.restSeconds : 0, weight: nil
                )
            }
        }
        guard !exercises.isEmpty, exercises.allSatisfy({ $0.reps != nil || $0.seconds != nil }) else { return nil }
        return Int((MFITSendBuilder.seconds(exercises) / StrengthConstants.secondsPerMinute).rounded(.up))
    }

    static func planned(mfit workout: StrengthWorkout, bodyweightKeys: Set<String> = []) -> StrengthPlannedContent {
        let plan = plan(workout)
        return planned(
            plan, blocks: workout.blocks, generated: [], minutes: predictedMinutes(plan), day: workout.day,
            heading: StrengthPageHeading(title: T.title(workout.title), subtitle: T.fromTeacher, origin: T.mfitOrigin), bodyweightKeys: bodyweightKeys
        )
    }

    static func planned(
        trainer workout: GeneratedStrengthWorkout, day: String, week: String?, isClaude: Bool, bodyweightKeys: Set<String> = []
    ) -> StrengthPlannedContent {
        planned(
            LiveStrengthPlans.from(trainer: workout, day: day, title: ""), blocks: [], generated: workout.exercises, minutes: Int(workout.estimatedMinutes.rounded()),
            day: day,
            heading: StrengthPageHeading(
                title: T.planTitle(workout.group), subtitle: isClaude ? T.fromClaude : T.fromPlan, origin: T.planOrigin(workout.place, week: week, isClaude: isClaude)
            ),
            bodyweightKeys: bodyweightKeys
        )
    }

    private static func planned(
        _ plan: LiveStrengthPlan, blocks: [StrengthBlock], generated: [GeneratedExercise], minutes: Int?, day: String, heading: StrengthPageHeading,
        bodyweightKeys: Set<String>
    ) -> StrengthPlannedContent {
        let count = plan.blocks.flatMap(\.exercises).count
        let numbers = [
            minutes.flatMap { $0 > 0 ? DSStatItem(value: T.minutes($0), caption: T.predictedTime) : nil },
            DSStatItem(value: "\(count)", caption: count == 1 ? T.exercise : T.exercises),
            DSStatItem(value: "\(plan.totalSets)", caption: T.sets),
        ].compactMap { $0 }
        let volume = StrengthOverview.plannedVolume(plan, bodyweightKeys: bodyweightKeys).map { DSStatItem(value: T.kilograms($0), caption: T.predictedVolume) }
        return StrengthPlannedContent(
            heading: heading, compactNumbers: numbers, wideNumbers: numbers + [volume].compactMap { $0 },
            groups: groups(plan, blocks: blocks, generated: generated, done: nil, day: day, bodyweightKeys: bodyweightKeys),
            muscles: muscles(plan, blocks: blocks, done: nil)
        )
    }

    static func muscles(_ plan: LiveStrengthPlan, blocks: [StrengthBlock], done: [String: [LiveStrengthSetResult]]?) -> StrengthMuscleOverview {
        let categories = categories(blocks, plan: plan)
        return StrengthOverview.muscles(plan.blocks.flatMap { block in
            block.exercises.map { exercise in
                StrengthMuscleEntry(
                    category: categories[exercise.id] ?? exercise.category, catalogId: StrengthCatalog.exercise(exercise.loadKey)?.id ?? exercise.exerciseKey,
                    sets: done.map { $0[exercise.id]?.count ?? 0 } ?? block.rounds
                )
            }
        }.filter { $0.sets > 0 })
    }

    static func groups(
        _ plan: LiveStrengthPlan, blocks: [StrengthBlock], generated: [GeneratedExercise] = [], done: [String: [LiveStrengthSetResult]]?, day: String?,
        bodyweightKeys: Set<String> = [], knowsBodyweight: Bool = false
    ) -> [StrengthPageGroup] {
        let blocks = matching(blocks, plan: plan)
        var number = 0
        return plan.blocks.enumerated().map { index, block in
            let original = blocks.indices.contains(index) ? blocks[index] : nil
            let rows = block.exercises.enumerated().map { position, exercise in
                number += 1
                let isBodyweight = StrengthOverview.isBodyweight(exercise, keys: bodyweightKeys) || (knowsBodyweight && exercise.bodyweight)
                let source = original?.exercises[position]
                let dose = T.dose(exercise, rounds: block.rounds, instruction: source?.detail)
                let trainer = generated.indices.contains(number - 1) ? generated[number - 1] : nil
                let rest = block.isSuperset ? nil : T.rest(block.restSeconds)
                let replaced = trainer?.replacedName.map { String(format: TrainerStrengthText.replacedFormat, $0) }
                return StrengthPageRow(
                    id: exercise.id, number: number, name: exercise.name, captions: [replaced, dose.note, rest].compactMap { $0 }, dose: dose.dose,
                    load: exercise.weight.flatMap { $0 > 0 ? StrengthText.weightLabel($0) : nil } ?? (isBodyweight ? T.bodyweight : nil),
                    tiles: tiles(exercise, sets: done?[exercise.id] ?? [], isBodyweight: isBodyweight),
                    emptySets: done != nil && (done?[exercise.id] ?? []).isEmpty ? T.noSetsDone : nil,
                    detail: detail(exercise, block: block, source: source, original: original, generated: trainer, plan: plan, day: day)
                )
            }
            return StrengthPageGroup(id: block.id, header: block.isSuperset ? T.groupHeader(rest: block.restSeconds, note: original?.note) : nil, rows: rows)
        }
    }

    private static func matching(_ blocks: [StrengthBlock], plan: LiveStrengthPlan) -> [StrengthBlock] {
        blocks.map { $0.exercises.map(\.name) } == plan.blocks.map { $0.exercises.map(\.name) } ? blocks : []
    }

    private static func tiles(_ exercise: LiveStrengthExercise, sets: [LiveStrengthSetResult], isBodyweight: Bool) -> [StrengthSetTile] {
        sets.enumerated().map { index, set in
            let weight = set.weight.flatMap { $0 > 0 ? $0 : nil }
            let value = exercise.kind == .timed ? set.seconds.map { "\($0) s" } : set.reps.map(String.init)
            let fit = StrengthOverview.fit(exercise, set: set)
            let load = weight.map(StrengthText.weightLabel)
            return StrengthSetTile(
                id: index, value: value ?? T.noValue, load: load ?? (isBodyweight ? T.bodyweightShort : T.noLoad), fit: fit,
                label: T.tileLabel(
                    number: index + 1, amount: T.amount(exercise, set: set), load: load ?? (isBodyweight ? T.bodyweight : T.noLoad), fit: fit
                )
            )
        }
    }

    private static func detail(
        _ exercise: LiveStrengthExercise, block: LiveStrengthBlock, source: StrengthExercise?, original: StrengthBlock?, generated: GeneratedExercise?,
        plan: LiveStrengthPlan, day: String?
    ) -> ExerciseDetailInput {
        if let generated { return .trainer(generated, day: day) }
        if let source, let original { return .mfit(source, block: original, day: day) }
        if plan.source == .trainer {
            return .trainer(GeneratedExercise(
                exerciseId: exercise.loadKey, name: exercise.name, category: exercise.category ?? "", exerciseName: exercise.exerciseKey, sets: block.rounds,
                reps: exercise.reps, seconds: exercise.seconds, restSeconds: block.restSeconds, weight: exercise.weight, perSide: exercise.perSide
            ), day: day)
        }
        let amount = exercise.seconds.map { "\($0) s" } ?? exercise.reps.map { "\($0) rep" }
        let rebuilt = StrengthExercise(
            name: exercise.name, detail: amount, category: exercise.category, exerciseKey: nil, reps: exercise.reps, seconds: exercise.seconds.map(Double.init),
            weight: exercise.weight
        )
        return .mfit(rebuilt, block: StrengthBlock(exercises: [rebuilt], sets: block.rounds, restSeconds: block.restSeconds > 0 ? Double(block.restSeconds) : nil), day: day)
    }
}
