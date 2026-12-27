import Foundation
import LoopCore

public enum StrengthGenerator {
    private typealias C = StrengthGeneratorConstants

    private struct Plan {
        var group: TrainerStrengthGroup
        var intensity: TrainerStrengthIntensity
        var minutes: Double
        var mobilityOnly: Bool
        var adjustments: [StrengthAdjustment]
        var empty: Bool
    }

    public static func workout(for session: TrainerStrengthSession, context: StrengthContext) -> GeneratedStrengthWorkout {
        let plan = plan(for: session, context: context)
        var workout = GeneratedStrengthWorkout(
            weekday: session.weekday, group: plan.group, intensity: plan.intensity, minutes: Int(plan.minutes.rounded()),
            place: session.place, exercises: [], adjustments: plan.adjustments
        )
        guard !plan.empty else { return workout }
        workout.exercises = select(plan: plan, place: session.place, context: context)
        if !workout.exercises.isEmpty, workout.estimatedMinutes < plan.minutes - C.toleranceMinutes {
            workout.minutes = Int(workout.estimatedMinutes.rounded())
        }
        if !context.pain.isEmpty, !workout.exercises.isEmpty {
            workout.adjustments.append(.pain(context.pain))
        }
        return workout
    }

    public static func alternatives(for exerciseId: String, in workout: GeneratedStrengthWorkout, context: StrengthContext) -> [CatalogExercise] {
        guard let current = StrengthCatalog.exercise(exerciseId) else { return [] }
        let used = Set(workout.exercises.map { StrengthCatalog.canonicalId($0.exerciseId) })
        return ordered(
            StrengthCatalog.all.filter {
                $0.pattern == current.pattern && $0.id != current.id && !used.contains($0.id) && $0.fits(workout.place, home: context.homeEquipment) && $0.loads.isDisjoint(with: context.pain)
            },
            block: context.block
        )
        .prefix(C.alternativesCount)
        .map { $0 }
    }

    public static func block(for day: Day) -> Int {
        let days = C.rotationEpoch.days(until: day.isoWeekStart)
        return days >= 0 ? days / C.rotationDays : (days + 1) / C.rotationDays - 1
    }

    private static func plan(for session: TrainerStrengthSession, context: StrengthContext) -> Plan {
        var plan = Plan(group: session.group, intensity: session.group == .mobility ? .light : session.intensity, minutes: Double(session.minutes), mobilityOnly: session.group == .mobility, adjustments: [], empty: false)
        if let days = context.daysToRace, days >= 0, days <= C.raceWeekDays {
            if days <= C.raceRestDays {
                plan.empty = true
                plan.adjustments = [.raceRest]
                return plan
            }
            return Plan(group: .core, intensity: .light, minutes: Double(C.raceWeekMinutes), mobilityOnly: true, adjustments: [.raceWeek], empty: false)
        }
        if !context.keepOriginal, let readiness = context.readiness, readiness < C.lowReadiness {
            return Plan(group: .core, intensity: .light, minutes: Double(C.lowReadinessMinutes), mobilityOnly: true, adjustments: [.lowReadiness(score: readiness)], empty: false)
        }
        if !context.keepOriginal, let kind = context.runKind, C.qualityKinds.contains(kind), C.legGroups.contains(session.group) {
            plan.group = .core
            plan.intensity = .light
            plan.minutes = min(plan.minutes, Double(StrengthSessionConstants.mobilityMinutes))
            plan.adjustments.append(.qualityDay(original: session.group))
        }
        if context.isRecoveryWeek {
            plan.minutes *= C.recoveryShare
            plan.adjustments.append(.recoveryWeek)
        }
        return plan
    }

    private static func select(plan: Plan, place: StrengthPlace, context: StrengthContext) -> [GeneratedExercise] {
        var pool = StrengthCatalog.all.filter { exercise in
            (plan.group == .mobility || exercise.focus.contains(plan.group)) && exercise.fits(place, home: context.homeEquipment) && exercise.loads.isDisjoint(with: context.pain)
                && (!plan.mobilityOnly || exercise.isMobility)
                && !(plan.mobilityOnly && context.objective == .mobility && isStatic(exercise))
        }
        var order = plan.mobilityOnly ? C.mobilityOrder : objectiveOrder(plan.group, objective: context.objective)
        if pool.isEmpty {
            pool = StrengthCatalog.all.filter { $0.isMobility && $0.fits(place, home: context.homeEquipment) && $0.loads.isEmpty }
            order = C.mobilityOrder
        }
        order = order.filter { !context.coveredPatterns.contains($0) } + order.filter { context.coveredPatterns.contains($0) }
        pool = ordered(pool, block: context.block)

        let target = plan.minutes * 60
        let tolerance = C.toleranceMinutes * 60
        let setLimit = lightSetLimit(plan: plan, place: place, context: context)
        var chosen: [GeneratedExercise] = []
        var sets: Int { chosen.reduce(0) { $0 + $1.sets } }
        var used: Set<String> = []
        var total = 0.0
        var progressed = true
        let limit = plan.group == .core || plan.group == .mobility ? C.maxCoreExercises : C.maxExercises
        while total < target - tolerance, progressed, chosen.count < limit {
            progressed = false
            for pattern in order where total < target - tolerance && chosen.count < limit {
                for candidate in pool where candidate.pattern == pattern && !used.contains(candidate.id) {
                    let exercise = generated(candidate, plan: plan, context: context, used: used)
                    used.insert(candidate.id)
                    used.insert(exercise.exerciseId)
                    guard total + exercise.estimatedSeconds <= target + tolerance, sets + exercise.sets <= setLimit else { continue }
                    chosen.append(exercise)
                    total += exercise.estimatedSeconds
                    progressed = true
                    break
                }
            }
        }
        var extra = 0
        let extraLimit = plan.intensity == .light && !plan.mobilityOnly ? C.maxLightExtraSets : C.maxExtraSets
        while total < target - tolerance, extra < extraLimit, !chosen.isEmpty {
            extra += 1
            for index in chosen.indices where total < target - tolerance {
                let perSet = chosen[index].workSeconds + Double(chosen[index].restSeconds)
                guard total + perSet <= target + tolerance, sets < setLimit else { continue }
                chosen[index].sets += 1
                total += perSet
            }
        }
        return chosen
    }

    private static func lightSetLimit(plan: Plan, place: StrengthPlace, context: StrengthContext) -> Int {
        guard plan.intensity == .light, !plan.mobilityOnly else { return .max }
        var heavy = plan
        heavy.intensity = .heavy
        return select(plan: heavy, place: place, context: context).reduce(0) { $0 + $1.sets }
    }

    private static func objectiveOrder(_ group: TrainerStrengthGroup, objective: StrengthObjective?) -> [MovementPattern] {
        let base = C.patternOrder[group] ?? []
        switch objective {
        case .performance: return C.performanceOrder[group] ?? base
        case .maintenance: return base.filter { !C.maintenanceExcluded.contains($0) }
        default: return base
        }
    }

    private static func isStatic(_ exercise: CatalogExercise) -> Bool {
        exercise.timed || exercise.id.contains(C.staticMobilityWord)
    }

    private static func generated(_ candidate: CatalogExercise, plan: Plan, context: StrengthContext, used: Set<String>) -> GeneratedExercise {
        var exercise = candidate
        var replaced: String?
        var replacedId: String?
        let swaps = Dictionary(context.swaps.map { (StrengthCatalog.canonicalId($0.key), StrengthCatalog.canonicalId($0.value)) }, uniquingKeysWith: { first, _ in first })
        if let swapId = swaps[candidate.id], let swap = StrengthCatalog.exercise(swapId), !used.contains(swapId), swap.loads.isDisjoint(with: context.pain) {
            exercise = swap
            replaced = candidate.name
            replacedId = candidate.id
        }
        let prescription = prescription(exercise, intensity: plan.intensity, recovery: plan.adjustments.contains(.recoveryWeek))
        let loaded = C.loadedEquipment.contains(exercise.equipment)
        let load = loaded ? load(for: exercise, reps: prescription.reps, context: context) : nil
        return GeneratedExercise(
            exerciseId: exercise.id, name: exercise.name, category: exercise.category, exerciseName: exercise.exerciseName,
            sets: prescription.sets, reps: prescription.reps, seconds: prescription.seconds, restSeconds: prescription.rest,
            weight: load?.weight, perSide: exercise.unilateral, replacedName: replaced, replacedId: replacedId,
            suggestedLoad: load?.suggestion
        )
    }

    static func load(for exercise: CatalogExercise, reps: Int?, context: StrengthContext) -> StrengthLoad? {
        if let records = context.loads[exercise.id], !records.isEmpty {
            return StrengthProgression.load(
                reps: reps, equipment: exercise.equipment, records: records, day: context.day, isRecoveryWeek: context.isRecoveryWeek
            ).map { StrengthLoad(weight: $0, suggestion: nil) }
        }
        return StrengthLoadSuggestion.suggest(for: exercise, reps: reps, history: context.loads).map { StrengthLoad(weight: $0.weight, suggestion: $0) }
    }

    private static func prescription(_ exercise: CatalogExercise, intensity: TrainerStrengthIntensity, recovery: Bool) -> StrengthPrescription {
        let base = basePrescription(exercise, intensity: intensity)
        guard recovery else { return base }
        return StrengthPrescription(sets: recoverySets(base.sets), reps: base.reps, seconds: base.seconds, rest: base.rest)
    }

    static func recoverySets(_ sets: Int) -> Int {
        max(1, Int((Double(sets) * C.recoveryShare).rounded()))
    }

    private static func basePrescription(_ exercise: CatalogExercise, intensity: TrainerStrengthIntensity) -> StrengthPrescription {
        if exercise.isMobility {
            return exercise.timed ? StrengthPrescription(sets: 2, reps: nil, seconds: 40, rest: 15) : StrengthPrescription(sets: 2, reps: 8, seconds: nil, rest: 15)
        }
        if exercise.pattern == .plyo {
            return StrengthPrescription(sets: 3, reps: 6, seconds: nil, rest: 90)
        }
        if C.coreLikePatterns.contains(exercise.pattern) {
            let sets = intensity == .light ? 2 : 3
            let rest = intensity == .heavy ? 45 : 30
            return exercise.timed
                ? StrengthPrescription(sets: sets, reps: nil, seconds: intensity == .heavy ? 45 : 30, rest: rest)
                : StrengthPrescription(sets: sets, reps: intensity == .heavy ? 12 : 10, seconds: nil, rest: rest)
        }
        if exercise.pattern == .calf {
            switch intensity {
            case .light: return StrengthPrescription(sets: 2, reps: 12, seconds: nil, rest: 45)
            case .moderate: return StrengthPrescription(sets: 3, reps: 12, seconds: nil, rest: 60)
            case .heavy: return StrengthPrescription(sets: 3, reps: 10, seconds: nil, rest: 60)
            }
        }
        if exercise.timed {
            return StrengthPrescription(sets: intensity == .light ? 2 : 3, reps: nil, seconds: 40, rest: 45)
        }
        let main = C.mainPatterns.contains(exercise.pattern) && C.mainEquipment.contains(exercise.equipment)
        switch (intensity, main) {
        case (.light, true): return StrengthPrescription(sets: 2, reps: 12, seconds: nil, rest: 60)
        case (.moderate, true): return StrengthPrescription(sets: 3, reps: 10, seconds: nil, rest: 90)
        case (.heavy, true): return StrengthPrescription(sets: 4, reps: 6, seconds: nil, rest: 150)
        case (.light, false): return StrengthPrescription(sets: 2, reps: 12, seconds: nil, rest: 45)
        case (.moderate, false): return StrengthPrescription(sets: 3, reps: 10, seconds: nil, rest: 60)
        case (.heavy, false): return StrengthPrescription(sets: 3, reps: 8, seconds: nil, rest: 90)
        }
    }

    private static func ordered(_ exercises: [CatalogExercise], block: Int) -> [CatalogExercise] {
        exercises
            .map { (exercise: $0, key: ($0.isIsolation ? 1 : 0, $0.isAdvanced ? 1 : 0, rank($0), C.basicExercises.contains($0.id) ? 0 : 1, complexity($0), shuffle($0.id, block: block))) }
            .sorted { $0.key < $1.key }
            .map(\.exercise)
    }

    private static func rank(_ exercise: CatalogExercise) -> Int {
        if C.bodyweightFirstPatterns.contains(exercise.pattern), exercise.equipment == .bodyweight { return -1 }
        let preference = C.patternEquipmentPreference[exercise.pattern] ?? C.equipmentPreference
        return preference.firstIndex(of: exercise.equipment) ?? preference.count
    }

    private static func complexity(_ exercise: CatalogExercise) -> Int {
        let tokens = exercise.exerciseName.split(separator: "_")
        if tokens.count > C.simpleTokenLimit || exercise.isCombo || exercise.isAdvanced { return 2 }
        return exercise.exerciseName.hasPrefix(C.weightedPrefix) ? 1 : 0
    }

    private static func shuffle(_ id: String, block: Int) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in "\(id)#\(block)".utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        hash = (hash ^ (hash >> 30)) &* 0xbf58476d1ce4e5b9
        hash = (hash ^ (hash >> 27)) &* 0x94d049bb133111eb
        return hash ^ (hash >> 31)
    }
}
