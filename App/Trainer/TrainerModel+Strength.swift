import Foundation
import Insights
import LoopCore

extension TrainerModel {
    var legacyStrengthSessions: [TrainerStrengthSession] { plan?.strength ?? standaloneStrength }

    var isMFITPaused: Bool { mfitPauses.covers(currentDay) }

    @discardableResult
    func reloadMFITPauses() -> Bool {
        let stored = MFITPauseStore(defaults: defaults).load()
        guard stored != mfitPauses else { return false }
        mfitPauses = stored
        return true
    }

    func mfitSessions(on day: Day) -> [TrainerStrengthSession] {
        guard !mfitPauses.covers(day) else { return [] }
        return storedMFITSessions.filter { $0.weekday == day.isoWeekday }
    }

    var storedMFITSessions: [TrainerStrengthSession] {
        legacyStrengthSessions.filter { $0.source == .mfit }
    }

    var strengthSessions: [TrainerStrengthSession] {
        mfitStrengthSessions + (strengthPlan?.sessions.filter { $0.source == .trainer } ?? [])
    }

    func isStrengthPlanActive(on day: Day) -> Bool {
        strengthPlan?.isActive(on: day) ?? false
    }

    func trainerSessions(on day: Day) -> [TrainerStrengthSession] {
        if let override = claudeOverride(on: day) { return [override] }
        guard isStrengthPlanActive(on: day) else { return [] }
        return strengthPlan?.sessions(on: day) ?? []
    }

    func claudeWorkout(on day: Day) -> ClaudeStoredWorkout? {
        claudeWorkout(claudeStore.workout(on: day), day: day)
    }

    private func claudeWorkout(_ stored: ClaudeStoredWorkout?, day: Day) -> ClaudeStoredWorkout? {
        guard let stored else { return nil }
        guard let planId = stored.planId else { return stored }
        guard let strengthPlan, strengthPlan.id == planId, strengthPlan.isActive(on: day) else { return nil }
        return stored
    }

    func isFreeClaudeDay(_ day: Day) -> Bool {
        claudeWorkout(on: day).map { $0.planId == nil } ?? false
    }

    static func strengthHistory(_ history: TrainerHistory, for session: TrainerStrengthSession, plan: StrengthPlan?) -> TrainerHistory {
        guard session.source == .trainer else { return history }
        var scoped = history
        scoped.strength = history.strength.filter { plan?.isActive(on: $0.day) ?? false }
        return scoped
    }

    func claudeOverride(on day: Day) -> TrainerStrengthSession? {
        guard let stored = claudeWorkout(on: day), stored.overridesMFIT else { return nil }
        let workout = stored.workout
        let id = UUID(uuidString: ClaudeConstants.overrideIdPrefix + day.iso.replacingOccurrences(of: "-", with: "")) ?? UUID()
        return TrainerStrengthSession(
            id: id, weekday: workout.weekday, group: workout.group,
            legLoad: ClaudeStrengthValidator.isHeavyLegs(workout) ? .heavy : .light, name: TrainerStrengthText.focusName(workout.group),
            source: .trainer, intensity: workout.intensity, minutes: workout.minutes, place: workout.place
        )
    }

    func plannedLegs(on day: Day) -> StrengthPlannedLegs? {
        if let stored = claudeWorkout(claudeStore.load(today: day)[day.iso], day: day) {
            return ClaudeStrengthValidator.isHeavyLegs(stored.workout) ? Self.plannedLegs(stored.workout) : nil
        }
        return heavyLegs(on: day, prefs: TrainerStrengthPrefsStore().load(), cache: StrengthProgramStore().load()).map { Self.plannedLegs($0.workout) }
    }

    func heavyLegs(
        on day: Day, prefs: TrainerStrengthPrefs, cache: StrengthProgramCache
    ) -> (session: TrainerStrengthSession, workout: GeneratedStrengthWorkout)? {
        trainerSessions(on: day).lazy.compactMap { session in
            self.strengthWorkout(sessionId: session.id, day: day, prefs: prefs, cache: cache).map { (session: session, workout: $0) }
        }.first { ClaudeStrengthValidator.isHeavyLegs($0.workout) }
    }

    func heavyLegsName() -> (Day) -> String? {
        let prefs = TrainerStrengthPrefsStore().load()
        let cache = StrengthProgramStore().load()
        return { day in
            let teacher = self.replacesMFIT(on: day) ? nil : self.mfitSessions(on: day).first { StrengthSessions.isHeavyLegs($0) }
            return teacher?.name ?? self.heavyLegs(on: day, prefs: prefs, cache: cache)?.session.name
        }
    }

    func heavyLegSessions(_ sessions: [TrainerStrengthSession]) -> [TrainerStrengthSession] {
        let context = StrengthContext(objective: strengthPlan?.objective, homeEquipment: TrainerStrengthPrefsStore().load().effectiveHomeEquipment)
        return sessions.filter { StrengthSessions.isHeavyLegs($0, context: context) }
    }

    func isRecoveryWeek(_ day: Day) -> Bool {
        plan?.weeks.first { $0.start == day.isoWeekStart }?.isRecovery ?? false
    }

    var runRaceDay: Day? {
        plan.flatMap { $0.target.kind == .race ? $0.target.date : nil }
    }

    static func plannedLegs(_ workout: GeneratedStrengthWorkout) -> StrengthPlannedLegs {
        StrengthPlannedLegs(sets: workout.exercises.reduce(0) { $0 + $1.sets }, legSets: ClaudeStrengthValidator.legSets(workout))
    }

    func strengthDone(on day: Day) -> Bool {
        history.strength.contains { $0.day == day && $0.counts }
    }

    func replacesMFIT(on day: Day) -> Bool {
        claudeOverride(on: day) != nil
    }

    func strengthWorkout(
        sessionId: UUID, day: Day, prefs: TrainerStrengthPrefs? = nil, cache: StrengthProgramCache? = nil, usesLocalData: Bool = true
    ) -> GeneratedStrengthWorkout? {
        guard let session = strengthSessions.first(where: { $0.id == sessionId }) ?? claudeOverride(on: day).flatMap({ $0.id == sessionId ? $0 : nil }) else { return nil }
        var context = TrainerStrengthContextBuilder.context(
            day: day, plan: plan, externalKind: !usesLocalData ? nil : externalWorkouts.first { $0.day == day }.map(ExternalDayKind.kind),
            readiness: usesLocalData && day == currentDay ? history.readiness[day] : nil,
            prefs: prefs ?? TrainerStrengthPrefsStore().load(), cache: cache ?? StrengthProgramStore().load(), schedule: StrengthSchedule()
        )
        if session.source == .trainer, let active = strengthPlan, active.isActive(on: day) {
            context.objective = active.objective
            context.daysToRace = [context.daysToRace, active.ownRaceDay.map { day.days(until: $0) }].compactMap { $0 }.filter { $0 >= 0 }.min() ?? context.daysToRace
        }
        if let stored = claudeWorkout(on: day), session.source == .trainer {
            return ClaudeStrengthApply.apply(stored.workout, session: session, context: context)
        }
        return StrengthGenerator.workout(for: session, context: context)
    }

    func strengthAlternatives(exerciseId: String, in workout: GeneratedStrengthWorkout, day: Day) -> [CatalogExercise] {
        let prefs = TrainerStrengthPrefsStore().load()
        let context = StrengthContext(pain: prefs.pain, block: StrengthGenerator.block(for: day), homeEquipment: prefs.effectiveHomeEquipment)
        return StrengthGenerator.alternatives(for: exerciseId, in: workout, context: context)
    }

    func strengthTally(weekStart: Day) -> [StrengthSourceTally] {
        let mfit = (0..<TrainerConstants.weekdayCount).flatMap { mfitSessions(on: weekStart.adding(days: $0)) }
        let trainer = strengthPlan?.sessions(weekStarting: weekStart, raceDay: runRaceDay) ?? []
        return StrengthTally.week(start: weekStart, sessions: mfit + trainer, done: history.strengthDoneCounts, isPlanActive: isStrengthPlanActive)
    }

    func suggestedStrength() -> [TrainerStrengthSession] {
        StrengthSuggestion.suggest(strengthSessions, structure: strengthWeekStructure())
    }

    func strengthWeekStructure() -> [Int: TrainerDayKind] {
        let week = currentDay.isoWeekStart
        return plan.map { plan in
            Dictionary(plan.workouts.filter { $0.day.isoWeekStart == week }.map { ($0.day.isoWeekday, $0.kind) }, uniquingKeysWith: { first, _ in first })
        } ?? ExternalDayKind.structure(externalWorkouts, week: week)
    }
}
