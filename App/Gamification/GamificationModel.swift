import Foundation
import Insights
import Observation
import Storage
import SwiftData
import LoopCore
import WorkoutAnalysis

@MainActor @Observable final class GamificationModel {
    private(set) var snapshot: GamificationSnapshot?
    private(set) var historyBoard: HistoryBadgeBoard?
    private(set) var challengeWeeks: [PhaseChallengeWeek] = []
    @ObservationIgnored var onBadgeToday: (() -> Void)?
    @ObservationIgnored private let store: GamificationStore
    @ObservationIgnored private let notifier: GamificationNotifier

    init(defaults: UserDefaults = AccountScope.current.defaults, notifier: GamificationNotifier = GamificationNotifier()) {
        self.store = GamificationStore(defaults: defaults)
        self.notifier = notifier
    }

    func refresh(trainer: TrainerModel, container: ModelContainer) async {
        await refreshHistory(today: trainer.currentDay, isComplete: trainer.historyReady(), container: container)
        guard let plan = trainer.plan else {
            snapshot = nil
            challengeWeeks = store.challengeWeeks()
            store.saveChallengeWeeks(challengeWeeks)
            return
        }
        let today = trainer.currentDay
        let since = plan.weeks.map(\.start).min() ?? today
        let frozen = PlanRunAnalyses.frozen(
            Self.merged(trainer.cycleHistory, trainer.history), stored: store.analyses(),
            analyzedFrom: today.adding(days: -TrainerConstants.deepAnalysisDays), since: since, now: .now
        )
        let ceiling = trainer.zoneBands.first { $0.zone == 2 }?.heartRateHigh
        let ceilings = PlanRunAnalyses.recording(store.ceilings(), current: ceiling, week: today.isoWeekStart, since: since, now: .now)
        let input = GamificationInput(
            plan: trainer.shownPlan ?? plan, isActive: trainer.hasActivePlan, history: frozen.history,
            strength: PlanStrengthSchedule(mfit: trainer.storedMFITSessions, plan: trainer.strengthPlan, pauses: trainer.mfitPauses),
            heartRateCeiling: ceiling, heartRateCeilings: ceilings.mapValues(\.bpm), today: today
        )
        let records = await Task.detached(priority: .utility) { Self.records(container: container, since: since) }.value
        let storedWeeks = store.weeks()
        let storedBadges = store.badges()
        let storedChallenges = store.challenges()
        let storedChallengeWeeks = store.challengeWeeks()
        let now = Date.now
        let result = await Task.detached(priority: .utility) {
            Self.compute(
                input, records: records, weeks: storedWeeks, badges: storedBadges, challenges: storedChallenges,
                challengeWeeks: storedChallengeWeeks, now: now
            )
        }.value
        guard !Task.isCancelled else { return }
        store.saveWeeks(result.snapshot.ledger)
        store.saveAnalyses(frozen.stored)
        store.saveCeilings(ceilings)
        store.saveChallenges(result.challenges)
        store.saveChallengeWeeks(result.snapshot.challengeWeeks)
        challengeWeeks = result.snapshot.challengeWeeks
        let fresh = result.snapshot.board.map { PlanBadges.newlyEarned($0, stored: storedBadges) } ?? []
        store.addBadges(fresh)
        snapshot = result.snapshot
        if fresh.contains(where: { $0.day == input.today }) { onBadgeToday?() }
        await notifier.notify(fresh + trainer.takeFinishedPlanBadges(), streak: result.snapshot.streak.current, today: input.today, defaults: store.defaults)
    }

    private func refreshHistory(today: Day, isComplete: Bool, container: ModelContainer) async {
        let stored = store.badges()
        let board = await Task.detached(priority: .utility) {
            HistoryBadges.board(activities: Self.historyActivities(container: container), stored: stored, today: today)
        }.value
        guard !Task.isCancelled else { return }
        historyBoard = board
        guard isComplete else { return }
        let fresh = PlanBadges.newlyEarned(board.board, stored: store.badges())
        store.addBadges(fresh)
        if fresh.contains(where: { $0.day == today }) { onBadgeToday?() }
        await notifier.notify(fresh, streak: 0, today: today, defaults: store.defaults)
    }

    func weekScore(displayedFrom start: Day) -> WeekScoreDisplay? {
        guard let snapshot, let week = snapshot.week(displayedFrom: start), let score = week.score else { return nil }
        let bars = PlanStreak.scoreBars(snapshot.ledger, shown: week.start, score: score.value)
        return WeekScoreDisplay(
            score: score, headline: GamificationText.headline(week), bars: bars,
            isAboveExpected: bars.last { $0.isShown }?.isAboveExpected ?? false
        )
    }

    var challengeTally: PhaseChallengeTally {
        PhaseChallengeHistory.tally(challengeWeeks)
    }

    nonisolated static func compute(
        _ input: GamificationInput, records: [PlanBadgeRecord], weeks: [PlanStreakWeek], badges: [PlanBadgeEarned], challenges: Set<String>,
        challengeWeeks: [PhaseChallengeWeek] = [], now: Date = .now
    ) -> (snapshot: GamificationSnapshot, challenges: Set<String>) {
        let results = PlanStreak.weeks(plan: input.plan, history: input.history, strength: input.strength, today: input.today)
        let ledger = PlanStreak.merged(weeks, with: results)
        let board = PlanBadges.board(plan: input.plan, history: input.history, strength: input.strength, records: records, stored: badges, storedWeeks: ledger, today: input.today)
        let challenge = input.isActive
            ? PhaseChallenges.state(
                plan: input.plan, history: input.history, today: input.today, heartRateCeiling: input.heartRateCeiling, completed: challenges,
                heartRateCeilings: input.heartRateCeilings
            )
            : nil
        let recorded = PhaseChallengeHistory.recording(
            challengeWeeks, current: challenge?.current, plan: input.plan, history: input.history, today: input.today, now: now
        )
        let snapshot = GamificationSnapshot(
            today: input.today, isActive: input.isActive, streak: PlanStreak.summary(ledger), weeks: results, ledger: ledger,
            board: board, challenge: challenge?.current, challengeWeeks: recorded
        )
        return (snapshot, challenge?.completed ?? challenges)
    }

    nonisolated static func merged(_ cycle: TrainerHistory, _ recent: TrainerHistory) -> TrainerHistory {
        let recentIds = Set(recent.runs.map(\.activityId))
        var merged = recent
        merged.runs = cycle.runs.filter { !recentIds.contains($0.activityId) } + recent.runs
        let strengthIds = Set(recent.strength.map(\.activityId))
        merged.strength = cycle.strength.filter { !strengthIds.contains($0.activityId) } + recent.strength
        merged.sleepSeconds = cycle.sleepSeconds.merging(recent.sleepSeconds) { _, new in new }
        return merged
    }

    nonisolated static func historyActivities(container: ModelContainer) -> [HistoryBadgeActivity] {
        var descriptor = FetchDescriptor<ActivityRecord>()
        descriptor.propertiesToFetch = [
            \.activityId, \.start, \.localDay, \.typeKey, \.distance, \.elevationGain, \.duration,
        ]
        let activities = (try? ModelContext(container).fetch(descriptor)) ?? []
        return activities.compactMap { activity in
            let isRun = ActivityTypeKey.isRun(activity.typeKey)
            guard activity.hasStart, isRun || ActivityTypeKey.isStrength(activity.typeKey) else { return nil }
            return HistoryBadgeActivity(
                id: activity.activityId, start: activity.start, day: activity.localDay.flatMap(Day.init(iso:)) ?? Day.today(now: activity.start),
                isRun: isRun, meters: activity.distance ?? 0, ascent: activity.elevationGain ?? 0, seconds: activity.duration ?? 0
            )
        }
    }

    nonisolated static func records(container: ModelContainer, since: Day) -> [PlanBadgeRecord] {
        let context = ModelContext(container)
        let runs = ((try? context.fetch(FetchDescriptor<ActivityRecord>())) ?? []).filter { $0.hasStart && ActivityTypeKey.isRun($0.typeKey) }
        let days = Dictionary(runs.map { ($0.activityId, $0.localDay.flatMap(Day.init(iso:)) ?? Day.today(now: $0.start)) }, uniquingKeysWith: { first, _ in first })
        let timeline = PersonalRecords.timeline(PersonalRecords.runEfforts(runs))
        return timeline.flatMap { id, records -> [PlanBadgeRecord] in
            guard let day = days[id], day >= since else { return [] }
            return records.records.map {
                PlanBadgeRecord(meters: $0.effort.meters, seconds: $0.effort.seconds, activityId: id, day: day, improved: !$0.isFirst)
            }
        }
    }
}
