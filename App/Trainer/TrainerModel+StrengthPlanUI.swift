import Foundation
import GarminAPI
import Insights
import LoopCore

extension TrainerModel {
    var mfitStrengthSessions: [TrainerStrengthSession] {
        isMFITPaused ? [] : storedMFITSessions
    }

    func strengthWeekRows() -> [TrainerStrengthWeekRow] {
        let start = currentDay.weekStart
        return (0..<7).flatMap { offset -> [TrainerStrengthWeekRow] in
            let day = start.adding(days: offset)
            let weekday = TrainerText.weekdayName(day.isoWeekday - 1)
            let done = history.strengthDoneCounts[day] ?? 0
            let isToday = day == currentDay
            let teacher = replacesMFIT(on: day) ? [] : mfitSessions(on: day)
            let mfit = teacher.enumerated().map { index, session in
                TrainerStrengthWeekRow(id: "\(day.iso)-\(session.id)", weekday: weekday, title: TrainerStrengthText.weekTitle(session), origin: TrainerStrengthText.originMFIT, isDone: index < done, isToday: isToday)
            }
            let trainer = trainerSessions(on: day).enumerated().map { index, session in
                TrainerStrengthWeekRow(
                    id: "\(day.iso)-\(session.id)", weekday: weekday, title: TrainerStrengthText.weekTitle(session),
                    origin: isClaudeDay(day) ? ClaudeText.source : TrainerStrengthText.originPlan,
                    route: .strengthDay(day.iso, session.id), isDone: teacher.count + index < done, isToday: isToday
                )
            }
            return mfit + trainer
        }
    }

    var isStrengthPlanEnded: Bool {
        strengthPlan.map { currentDay > $0.end } ?? false
    }

    func strengthPlanDone(_ plan: StrengthPlan) -> Int {
        plan.doneCount(done: history.strengthDoneCounts, mfit: storedMFITSessions, pauses: mfitPauses, raceDay: runRaceDay)
    }

    func strengthTargetRace() -> TrainerRaceOption? {
        let options = raceOptions()
        if let plan, plan.endedOn == nil, plan.target.kind == .race, let raceId = plan.target.raceId,
           let race = options.first(where: { $0.id == raceId }) {
            return race
        }
        return options.first
    }

    func resolvedStrengthPlan(_ plan: StrengthPlan) -> StrengthPlan {
        guard case .untilRace(let raceId, _) = plan.validity else { return plan }
        var resolved = plan
        if let race = raceOption(id: raceId) {
            resolved.validity = .untilRace(raceId: raceId, raceDay: race.day)
        } else {
            resolved.validity = .untilDate(plan.end)
        }
        return resolved
    }

    func repeatStrengthPlan() async {
        guard let strengthPlan else { return }
        await saveStrengthPlan(strengthPlan.repeated(after: currentDay))
    }

    func strengthDayCard(_ line: TrainerStrengthLine, day: Day) -> StrengthDayCardModel {
        guard line.source == .trainer, let workout = strengthWorkout(sessionId: line.id, day: day) else {
            return StrengthDayCardModel(
                source: line.source, isClaude: line.isClaude, minutes: nil, title: line.name, subtitle: nil,
                isDone: line.isDone, showsLink: line.source == .trainer
            )
        }
        return planDayCard(workout, day: day, isClaude: line.isClaude, isDone: line.isDone)
    }

    func strengthPreviews(_ sessions: [TrainerWeekStrength]) -> [String: TrainerWeekStrengthPreview] {
        observeWeekChanges()
        let done = donePreviews(sessions.filter(\.isDone))
        let pending = sessions.filter { !$0.isDone }
        guard !pending.isEmpty else { return done }
        let prefs = TrainerStrengthPrefsStore().load()
        let cache = StrengthProgramStore().load()
        return Dictionary(pending.compactMap { session in
            strengthPreview(session, prefs: prefs, cache: cache).map { (session.id, $0) }
        }) { first, _ in first }.merging(done) { first, _ in first }
    }

    private func donePreviews(_ sessions: [TrainerWeekStrength]) -> [String: TrainerWeekStrengthPreview] {
        guard !sessions.isEmpty else { return [:] }
        let records = StrengthSetsStore().recordsByActivity()
        return Dictionary(sessions.compactMap { session in
            session.activity.flatMap { records[$0.activityId] }.map { (session.id, TrainerWeekStrengthPreview(sets: TrainerWeekStrengthSets(record: $0))) }
        }) { first, _ in first }
    }

    private func observeWeekChanges() { _ = (weekRevision, StrengthSetsChanges.shared.revision) }

    private func strengthPreview(_ session: TrainerWeekStrength, prefs: TrainerStrengthPrefs, cache: StrengthProgramCache) -> TrainerWeekStrengthPreview? {
        guard let line = session.line, let day = Day(iso: session.dayIso) else { return nil }
        if line.source == .mfit {
            return TrainerMFITStrength.workout(line.id, in: cache).flatMap { workout in
                let plan = StrengthPageBuilder.plan(StrengthWorkout(id: workout.id, day: day.iso, title: workout.title, blocks: workout.blocks))
                return TrainerWeekStrengthPreview(minutes: StrengthPageBuilder.predictedMinutes(plan), sets: TrainerWeekStrengthSets(plan: plan))
            }
        }
        return strengthWorkout(sessionId: line.id, day: day, prefs: prefs, cache: cache).map { workout in
            TrainerWeekStrengthPreview(
                minutes: Int(workout.estimatedMinutes.rounded()), adjustedName: workout.adjustments.isEmpty ? nil : TrainerStrengthText.focusName(workout.group),
                sets: TrainerWeekStrengthSets(plan: LiveStrengthPlans.from(trainer: workout, day: day.iso, title: ""))
            )
        }
    }

    func planDayCard(_ workout: GeneratedStrengthWorkout, day: Day, isClaude: Bool, isDone: Bool) -> StrengthDayCardModel {
        let active = strengthPlan.flatMap { $0.isActive(on: day) ? $0 : nil }
        let week = isClaude ? nil : active?.week(on: day)
        let planGroup = active?.sessions.first { $0.source == .trainer && $0.weekday == workout.weekday }?.group
        let focusNote = isClaude ? planGroup.flatMap { $0 == workout.group ? nil : StrengthPlanText.claudeFocusChanged(built: workout.group, plan: $0) } : nil
        return StrengthPlanDraftLogic.planDayCard(
            group: workout.group, minutes: workout.estimatedMinutes, exercises: workout.exercises.count, week: week,
            weeks: active?.totalWeeks ?? 0, note: focusNote ?? workout.adjustments.first.map(TrainerStrengthText.adjustmentTitle),
            isClaude: isClaude, isDone: isDone
        )
    }
}

extension TrainerModel {
    func strengthPlanDraft(for request: StrengthPlanFormRequest) -> StrengthPlanDraft {
        let today = currentDay
        let target = strengthTargetRace()
        switch request {
        case .new(let objective):
            return StrengthPlanDraftLogic.empty(objective: objective, today: today, race: target)
        case .edit:
            guard let plan = strengthPlan else { return StrengthPlanDraftLogic.empty(objective: .mobility, today: today, race: target) }
            let resolved = resolvedStrengthPlan(plan)
            var race: TrainerRaceOption?
            if case .untilRace(let raceId, _) = resolved.validity { race = raceOption(id: raceId) }
            return StrengthPlanDraftLogic.draft(from: resolved, race: race, targetRace: target)
        }
    }

    func setStrengthBuilder(_ builder: StrengthPlanBuilder) async {
        guard var updated = strengthPlan, updated.builder != builder else { return }
        updated.builder = builder
        await saveStrengthPlan(resolvedStrengthPlan(updated))
    }
}
