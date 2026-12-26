import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerEngine {
    public static func reorderDraft(
        _ plan: TrainerPlan, strength: StrengthPlan?, today: Day, doneDays: Set<Day>, strengthDoneDays: Set<Day>,
        doneElsewhere: Set<Day> = [], original: [TrainerWorkout]? = nil, allowsNoDays: Bool = false
    ) -> TrainerReorderDraft? {
        let week = today.isoWeekStart
        let weekWorkouts = plan.workouts.filter { $0.day.isoWeekStart == week }.sorted { $0.day < $1.day }
        let days = weekWorkouts
            .filter { $0.day >= today && !doneDays.contains($0.day) && $0.kind != .race }
            .map(\.day)
        guard !days.isEmpty || allowsNoDays else { return nil }
        let missed = weekWorkouts.filter { isMissed($0, today: today, doneDays: doneDays, doneElsewhere: doneElsewhere) }
        var workouts: [TrainerReorderSource: TrainerWorkout] = [:]
        var slots: [Day: TrainerReorderSource] = [:]
        for workout in weekWorkouts where days.contains(workout.day) && workout.kind != .off {
            workouts[.planned(workout.day)] = workout
            slots[workout.day] = .planned(workout.day)
        }
        for workout in missed { workouts[.planned(workout.day)] = workout }
        let removed = removedWorkouts(original: original ?? [], current: weekWorkouts)
        for workout in removed { workouts[.original(workout.day)] = workout }
        let removedMissed = removed.filter { isMissed($0, today: today, doneDays: doneDays, doneElsewhere: doneElsewhere) }
        let entries = strength?.weekEntries(today) ?? []
        let reorderStrength = entries
            .filter { entry in
                let current = entry.day ?? entry.origin
                return current >= today && !strengthDoneDays.contains(current) && strength?.isActive(on: entry.origin) == true
            }
            .map { TrainerReorderStrength(session: $0.session, origin: $0.origin, day: $0.day) }
            .sorted { ($0.day ?? $0.origin, $0.origin) < ($1.day ?? $1.origin, $1.origin) }
        let strengthDays = (0..<C.daysPerWeek).map { week.adding(days: $0) }.filter { $0 >= today && strength?.isActive(on: $0) == true }
        return TrainerReorderDraft(
            week: week, today: today, days: days, workouts: workouts, slots: slots,
            tray: missed.map { .planned($0.day) } + removed.map { .original($0.day) },
            missed: Set(missed.map { .planned($0.day) } + removedMissed.map { .original($0.day) }),
            strength: reorderStrength, strengthDays: strengthDays, original: original
        )
    }

    static func isMissed(_ workout: TrainerWorkout, today: Day, doneDays: Set<Day>, doneElsewhere: Set<Day>) -> Bool {
        workout.day < today && !doneDays.contains(workout.day) && !doneElsewhere.contains(workout.day)
            && C.reorderMissedKinds.contains(workout.kind)
    }

    static func removedWorkouts(original: [TrainerWorkout], current: [TrainerWorkout]) -> [TrainerWorkout] {
        var left = current.filter { $0.kind != .off }
        var open = original.filter { $0.kind != .off && $0.kind != .race }.sorted { $0.day < $1.day }
        let matches: [(TrainerWorkout, TrainerWorkout) -> Bool] = [
            { $0.day == $1.day && $0.isSameWorkout(as: $1) },
            { $0.isSameWorkout(as: $1) },
            { $0.day == $1.day && $0.kind == $1.kind },
            { $0.kind == $1.kind },
        ]
        for matches in matches {
            open = open.filter { workout in
                guard let index = left.firstIndex(where: { matches(workout, $0) }) else { return true }
                left.remove(at: index)
                return false
            }
        }
        return open
    }

    public static func reorderedWeek(_ plan: TrainerPlan, draft: TrainerReorderDraft) -> [TrainerWorkout] {
        let placed = Set(draft.slots.values).union(draft.doneChoices.values.compactMap(\.source))
        return plan.workouts.filter { $0.day.isoWeekStart == draft.week }.sorted { $0.day < $1.day }.map { workout in
            if let choice = draft.doneChoices[workout.day] { return doneWorkout(choice, on: workout.day, draft: draft) ?? workout }
            if draft.days.contains(workout.day) {
                guard let source = draft.slots[workout.day], var moved = draft.workouts[source] else {
                    if let rest = draft.original?.first(where: { $0.day == workout.day && $0.kind == .off }) { return rest }
                    return workout.kind == .off ? workout : reorderOff(workout.day)
                }
                moved.day = workout.day
                if source.day != workout.day { moved.edited = true }
                return moved
            }
            if placed.contains(.planned(workout.day)), draft.missed.contains(.planned(workout.day)) { return reorderOff(workout.day) }
            if let restored = draft.restoredPast[workout.day] {
                return placed.contains(.original(workout.day)) ? reorderOff(workout.day) : restored
            }
            return workout
        }
    }

    public static func reorderWeek(_ plan: TrainerPlan, draft: TrainerReorderDraft, now: Date) -> TrainerPlan {
        let week = reorderedWeek(plan, draft: draft)
        let before = plan.workouts.filter { $0.day.isoWeekStart == draft.week }
        let changes = week.compactMap { new -> TrainerChange? in
            guard let old = before.first(where: { $0.day == new.day }), old != new else { return nil }
            return editChange(old: old, new: new, reason: T.editedByYou)
        }
        guard !changes.isEmpty else { return plan }
        let replaced = draft.doneChoices.keys
        let previousPostpone = longPostpone(plan, week: draft.week)
        let workouts = plan.workouts.map { workout in week.first { $0.day == workout.day } ?? workout }
        let delta = week.reduce(0) { $0 + $1.totalMeters } - before.reduce(0) { $0 + $1.totalMeters }
        var result = finish(
            plan, weeks: weeks(of: plan, adding: delta, on: draft.week), workouts: workouts, paces: plan.paces,
            processed: plan.processedActivityIds, trigger: .edited(TrainerEdit(days: changes.compactMap(\.day))), now: now,
            summary: T.reorderedWeekSummary, changes: changes
        )
        result.movedWorkouts.removeAll { $0.from.isoWeekStart == draft.week }
        result.replacedDays = Set(plan.replacedDays.filter { $0.isoWeekStart == draft.week }).union(replaced).sorted()
        result.postponedLongs.removeAll { $0.isoWeekStart == draft.week }
        if let long = draft.slots.first(where: { draft.workouts[$0.value]?.kind == .long }) {
            let origin: Day = if case .planned(let day) = long.value { previousPostpone?.from ?? day } else { long.value.day }
            if long.key == origin.adding(days: 1) { result.postponedLongs.append(origin) }
        }
        return result
    }

    public static func reorderWarnings(_ plan: TrainerPlan, draft: TrainerReorderDraft) -> [TrainerReorderWarning] {
        let byDay = Dictionary(reorderedWeek(plan, draft: draft).map { ($0.day, $0) }, uniquingKeysWith: { lhs, _ in lhs })
        let editable = Set(draft.days)
        let warnings: [TrainerReorderWarning] = (0..<(C.daysPerWeek - 1)).compactMap { offset in
            let first = draft.week.adding(days: offset)
            let second = first.adding(days: 1)
            guard editable.contains(first) || editable.contains(second),
                  let a = byDay[first], let b = byDay[second] else { return nil }
            if C.qualityKinds.contains(a.kind), b.kind == .long {
                return T.reorderEveOfLong(quality: a, long: b, fix: longFix(draft: draft, long: second))
            }
            if a.kind == .long, C.qualityKinds.contains(b.kind) { return T.reorderAfterLong(long: a, quality: b) }
            if C.reorderHardKinds.contains(a.kind), C.reorderHardKinds.contains(b.kind), a.kind != .long, b.kind != .long {
                return T.reorderBackToBack(a, b)
            }
            return nil
        }
        let everyDay = Dictionary(plan.workouts.map { ($0.day, $0) }, uniquingKeysWith: { lhs, _ in lhs }).merging(byDay) { _, new in new }
        guard let conflict = strongLongConflict(everyDay, changed: editable),
              !warnings.contains(where: { $0.first == conflict.long.day && $0.kind == .afterLong }) else { return warnings }
        return warnings + [TrainerReorderWarning(
            kind: .strongLongRest, first: conflict.long.day, second: conflict.quality.day, title: T.strongLongRestTitle,
            text: T.strongLongRest(long: conflict.long, quality: conflict.quality), fix: nil
        )]
    }

    private static func longFix(draft: TrainerReorderDraft, long: Day) -> TrainerReorderFix? {
        let next = long.adding(days: 1)
        guard next.isoWeekStart == draft.week, draft.days.contains(next), draft.days.contains(long),
              let source = draft.slots[long] else { return nil }
        if let occupant = draft.slots[next], let workout = draft.workouts[occupant], C.reorderHardKinds.contains(workout.kind) { return nil }
        return TrainerReorderFix(source: source, target: next, label: T.reorderLongFix(next))
    }

    static func reorderOff(_ day: Day) -> TrainerWorkout {
        var off = offWorkout(day: day, rationale: T.reorderedOffRationale)
        off.edited = true
        return off
    }
}

extension TrainerReorderDraft {
    public func workout(on day: Day) -> TrainerWorkout? {
        guard let source = slots[day], var workout = workouts[source] else { return nil }
        workout.day = day
        return workout
    }

    public func trayWorkouts() -> [TrainerWorkout] {
        tray.compactMap { workouts[$0] }
    }

    public func slot(of source: TrainerReorderSource) -> Day? {
        slots.first { $0.value == source }?.key
    }

    public mutating func place(_ source: TrainerReorderSource, on target: Day) {
        guard days.contains(target), workouts[source] != nil else { return }
        let current = slot(of: source)
        guard current != target else { return }
        let occupant = slots[target]
        slots[target] = source
        tray.removeAll { $0 == source }
        if let current {
            slots[current] = occupant
        } else if let occupant {
            tray.append(occupant)
        }
    }

    public mutating func remove(_ source: TrainerReorderSource) {
        guard let current = slot(of: source) else { return }
        slots[current] = nil
        tray.append(source)
    }

    public mutating func placeStrength(_ id: UUID, on day: Day?) {
        guard let index = strength.firstIndex(where: { $0.id == id }) else { return }
        if let day, !strengthDays.contains(day) { return }
        strength[index].day = day
    }

    public func strength(on day: Day) -> [TrainerReorderStrength] {
        strength.filter { $0.day == day }
    }

    public var strengthOutside: [TrainerReorderStrength] {
        strength.filter { $0.day == nil }
    }

    public var strengthEntries: [StrengthWeekEntry] {
        strength.map { StrengthWeekEntry(session: $0.session, origin: $0.origin, day: $0.day) }
    }
}
