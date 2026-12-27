import Foundation
import Insights
import Storage
import SwiftData
import Testing
import LoopCore
import WorkoutAnalysis
@testable import loop

@MainActor @Suite struct GamificationTests {
    private let monday = Day(year: 2026, month: 11, day: 30)

    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "gamification-\(UUID())")!
    }

    private func week(gaps: [PlanWeekGap], counts: Bool = false, canStillCount: Bool = true, score: PlanWeekScore? = nil, longClosed: Bool? = nil, strength: (Int, Int) = (0, 0)) -> PlanWeekResult {
        PlanWeekResult(
            index: 3, start: monday, phase: .base, isLight: false, isClosed: false, plannedMeters: 50_000, doneMeters: 30_000,
            strongOnTarget: 1, strongMissed: 0, strongPending: 1, longClosed: longClosed, strengthDone: strength.0, strengthPlanned: strength.1,
            counts: counts, canStillCount: canStillCount, gaps: gaps, score: score
        )
    }

    @Test func storeKeepsWeeksBadgesAndChallengesAsUnionLists() throws {
        let store = GamificationStore(defaults: defaults())
        let badge = PlanBadgeEarned(id: "long-20", block: "2026-11-09", kind: .long, title: "Longão 20 km", day: monday, activityId: 7)

        store.saveWeeks([PlanStreakWeek(start: monday, counted: true, score: 84)])
        store.addBadges([badge])
        store.addBadges([badge])
        store.saveChallenges(["a|qualityOnTarget"])

        #expect(store.weeks() == [PlanStreakWeek(start: monday, counted: true, score: 84)])
        #expect(store.badges() == [badge])
        #expect(store.challenges() == ["a|qualityOnTarget"])
        #expect(DeviceSyncConstants.unionKeys.isSuperset(of: [
            GamificationConstants.weeksDefaultsKey, GamificationConstants.badgesDefaultsKey, GamificationConstants.challengesDefaultsKey,
        ]))
    }

    @Test func storeKeepsRunAnalysesAndCeilingsAsUnionLists() {
        let store = GamificationStore(defaults: defaults())
        let run = TrainerRun(activityId: 9, day: monday, meters: 10_000, seconds: 3_000, kind: .tempo, pauses: 0, activeOnTarget: 2, activeTotal: 3)

        let seen = Date(timeIntervalSince1970: 1_800_000_000)
        store.saveAnalyses([PlanRunAnalysis(run: run, analyzedAt: seen)])
        store.saveCeilings([monday: PlanHeartRateCeiling(bpm: 152, seenAt: seen)])

        #expect(store.analyses() == [PlanRunAnalysis(run: run, analyzedAt: seen)])
        #expect(store.ceilings() == [monday: PlanHeartRateCeiling(bpm: 152, seenAt: seen)])
        #expect(DeviceSyncConstants.unionKeys.isSuperset(of: [GamificationConstants.analysesDefaultsKey, GamificationConstants.ceilingsDefaultsKey]))
        #expect(DeviceSyncConstants.trackedKeys.contains(GamificationConstants.analysesDefaultsKey))
        #expect(DeviceSyncConstants.trackedKeys.contains(GamificationConstants.ceilingsDefaultsKey))
    }

    @Test func storeKeepsChallengeWeeksAsAUnionList() {
        let store = GamificationStore(defaults: defaults())
        let ticks = [PhaseChallengeTick(day: monday, state: .done, heartRate: 148, activityId: 1)]
        let open = PhaseChallengeWeek(
            key: "k", weekStart: monday, weekIndex: 4, phase: .base, kind: .easyHeartRate, heartRateCeiling: 150,
            evidence: PhaseChallengeEvidence(flagged: 2, total: 3), ticks: ticks, isClosed: false, recordedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
        let closed = PhaseChallengeWeek(
            key: "k", weekStart: monday, weekIndex: 4, phase: .base, kind: .easyHeartRate, heartRateCeiling: 150,
            evidence: open.evidence, ticks: ticks, isClosed: true, recordedAt: open.recordedAt
        )

        let other = GamificationStore(defaults: defaults())
        store.saveChallengeWeeks([open])
        other.saveChallengeWeeks([closed])
        let key = GamificationConstants.challengeWeeksDefaultsKey
        store.defaults.set((store.defaults.stringArray(forKey: key) ?? []) + (other.defaults.stringArray(forKey: key) ?? []), forKey: key)

        #expect(store.challengeWeeks() == [closed])
        #expect(store.defaults.stringArray(forKey: key)?.count == 2)
        store.saveChallengeWeeks(store.challengeWeeks())
        #expect(store.defaults.stringArray(forKey: key)?.count == 1)
        #expect(DeviceSyncConstants.unionKeys.contains(GamificationConstants.challengeWeeksDefaultsKey))
        #expect(DeviceSyncConstants.trackedKeys.contains(GamificationConstants.challengeWeeksDefaultsKey))
    }

    @Test func challengeHistoryTexts() {
        let ticks = [
            PhaseChallengeTick(day: monday, state: .done, heartRate: nil, activityId: 1),
            PhaseChallengeTick(day: monday.adding(days: 3), state: .failed, heartRate: nil, activityId: nil),
        ]
        let week = PhaseChallengeWeek(
            key: "k", weekStart: monday, weekIndex: 3, phase: .base, kind: .qualityOnTarget, heartRateCeiling: nil,
            evidence: PhaseChallengeEvidence(flagged: 3, total: 4), ticks: ticks, isClosed: true, recordedAt: .now
        )

        #expect(GamificationText.tally(PhaseChallengeTally(done: 3, missed: 1, streak: 2)) == "3 feitos · 1 não feito · 2 seguidos")
        #expect(GamificationText.tally(PhaseChallengeTally(done: 1, missed: 0, streak: 1)) == "1 feito · 0 não feitos · 1 seguido")
        #expect(GamificationText.challengesHeader(phase: .build, weekIndex: 5, weekCount: 18) == "Construção · semana 5 de 18")
        #expect(GamificationText.challengeShortGoal(week) == "2 treinos fortes com os tiros no alvo")
        #expect(GamificationText.challengeWeekLine(week) == "Semana 3 · 30 nov a 6 dez · base · 1 de 2")
    }

    @Test func streakDetailSaysWhatIsMissing() {
        #expect(GamificationText.streakTitle(6) == "6 semanas no plano")
        #expect(GamificationText.streakTitle(1) == "1 semana no plano")
        #expect(GamificationText.streakDetail(record: 9, week: week(gaps: [.long, .strength(1)])) == "Recorde: 9. Esta semana fecha no domingo; faltam o longão e 1 força.")
        #expect(GamificationText.streakDetail(record: 9, week: week(gaps: [], canStillCount: false)).hasSuffix("a sequência recomeça na próxima."))
        #expect(GamificationText.streakDetail(record: 2, week: week(gaps: [], counts: true)) == "Recorde: 2. Esta semana já está no plano.")
    }

    @Test func headlineNamesTheFirstProblem() {
        let score = PlanWeekScore(value: 84, execution: 92, volumePercent: 93, strengthDone: 0, strengthPlanned: 6, sleepSeconds: 24_300, sleepScore: 80)

        #expect(GamificationText.headline(week(gaps: [], score: score, longClosed: false)) == "Boa semana, longão encurtado")
        #expect(GamificationText.headline(week(gaps: [], score: score, longClosed: true)) == "Boa semana")
        #expect(GamificationText.sleepAverage(24_300) == "6h45")
        #expect(GamificationText.strengthCount(score) == "0/6")
    }

    @Test func challengeTextsComeFromTheEvidence() {
        let challenge = PhaseChallenge(
            key: "k", kind: .easyHeartRate, phase: .base, heartRateCeiling: 155, evidence: PhaseChallengeEvidence(flagged: 5, total: 9),
            weekStart: monday, ticks: [
                PhaseChallengeTick(day: monday, state: .done, heartRate: 148, activityId: 1),
                PhaseChallengeTick(day: monday.adding(days: 2), state: .pending, heartRate: nil, activityId: nil),
                PhaseChallengeTick(day: monday.adding(days: 4), state: .pending, heartRate: nil, activityId: nil),
            ],
            daysLeft: 4
        )

        #expect(GamificationText.challengeGoal(challenge) == "3 rodagens em Z2 sem passar de 155 bpm")
        #expect(GamificationText.challengeWhy(challenge) == "Nas últimas 4 semanas, 5 de 9 rodagens passaram da Z2. O treinador escolheu este desafio para a fase de base.")
        #expect(GamificationText.tick(challenge.ticks[0], kind: .easyHeartRate) == "seg 148")
        #expect(GamificationText.compactLine(challenge) == "Desafio da base · ✓\u{00A0}seg 148 · qua · sex")
    }

    @Test func emailCarriesTheWeekScore() throws {
        let score = PlanWeekScore(value: 84, execution: 92, volumePercent: 93, strengthDone: 0, strengthPlanned: 6, sleepSeconds: 24_300, sleepScore: 80)
        let bars = [55, 70, 84].enumerated().map { PlanScoreBar(start: monday.adding(days: $0.offset * 7), value: $0.element, isShown: $0.offset == 2, isAboveExpected: false) }
        let display = WeekScoreDisplay(score: score, headline: "Boa semana, longão encurtado", bars: bars, isAboveExpected: false)
        let encoded = try #require(WeeklyEmailBuilder.weekScore(display))
        let json = try #require(String(data: JSONEncoder().encode(encoded), encoding: .utf8))

        #expect(encoded == WeeklyEmailWeekScore(
            score: 84, headline: "Boa semana, longão encurtado", aboveExpected: false, execution: 92, volume: 93,
            strength: WeeklyEmailCount(done: 0, planned: 6), sleepMinutes: 405, history: [55, 70, 84]
        ))
        #expect(json.contains("\"execution\":92"))
        #expect(WeeklyEmailBuilder.weekScore(nil) == nil)
    }

    @Test func finishedPlanIsSavedOnceAndNoticedOnce() throws {
        let defaults = try #require(UserDefaults(suiteName: "finished-\(UUID().uuidString)"))
        let container = try TrainingSchema.container(inMemory: true)
        let trainer = TrainerModel(container: container, defaults: defaults)
        let badge = PlanBadgeEarned(id: "planDone-2030-01-07", block: "2030-01-07", kind: .planDone, title: "Plano concluído", day: monday, activityId: nil)
        trainer.recordFinishedPlan(badge)
        trainer.recordFinishedPlan(badge)
        #expect(GamificationStore(defaults: defaults).badges() == [badge])
        #expect(trainer.takeFinishedPlanBadges() == [badge])
        #expect(trainer.takeFinishedPlanBadges().isEmpty)
    }

    @Test func partialHistoryIsShownButNotSaved() async throws {
        let defaults = try #require(UserDefaults(suiteName: "partial-\(UUID().uuidString)"))
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(ActivityRecord(activityId: 1, typeKey: "running", name: "Corrida", start: .now.addingTimeInterval(-86_400), distance: 21_100, duration: 7_000))
        try context.save()
        let trainer = TrainerModel(container: container, defaults: defaults)
        let model = GamificationModel(defaults: defaults)
        trainer.historyReady = { false }
        await model.refresh(trainer: trainer, container: container)
        #expect(model.historyBoard?.board.earnedCount == 2)
        #expect(GamificationStore(defaults: defaults).badges().isEmpty)
    }

    @Test func badgeNoticeIsAPlanPreference() {
        #expect(NotificationPreferences.kinds(in: .plan).contains(.planBadges))
        #expect(NotificationPreferences.owns(.planBadges, id: GamificationConstants.noticeIdPrefix + "2026-11-09|long-20"))
    }

    @Test func mergedHistoryPrefersRecentRuns() {
        let old = TrainerRun(activityId: 1, day: monday, meters: 10_000, seconds: 3_000, kind: .easy)
        let fresh = TrainerRun(activityId: 1, day: monday, meters: 10_000, seconds: 3_000, kind: .easy, score: 90)
        let older = TrainerRun(activityId: 2, day: monday.adding(days: -60), meters: 8_000, seconds: 2_400, kind: .easy)
        let merged = GamificationModel.merged(TrainerHistory(runs: [old, older]), TrainerHistory(runs: [fresh]))

        #expect(merged.runs.count == 2)
        #expect(merged.runs.first { $0.activityId == 1 }?.score == 90)
    }
}
