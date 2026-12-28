import Foundation
import Insights
import LoopCore
import Metrics
import WorkoutAnalysis
@testable import loop

enum PageTextFixtures {
    static let day = Day(iso: "2026-11-09")!

    static let weekReview = WeeklyReviewInput(
        doneKm: 58, plannedKm: 65, runs: 5, plannedRuns: 6,
        days: [
            WeeklyReviewDay(weekday: "terça", noun: "limiar", kind: .quality, plannedKm: 12, doneKm: 12, status: .done, score: 90),
            WeeklyReviewDay(weekday: "quarta", noun: "rodagem", kind: .easy, plannedKm: 7, doneKm: nil, status: .missed),
            WeeklyReviewDay(weekday: "sábado", noun: "longão", kind: .long, plannedKm: 20, doneKm: 20, status: .done),
        ],
        strength: WeeklyReviewCount(done: 2, planned: 2),
        recovery: WeeklyReviewRecovery(readiness: [60, 68], hrv: [50, 54], hrvRange: 45...60, sleepSeconds: [24_000, 24_000], load: 470, previousLoad: 500, acuteChronic: 1.1),
        next: WeeklyReviewNext(index: 5, total: 12, reason: "Semana de carga por causa da prova Exemplo.", plannedKm: 68, longBefore: "Longão 20 km", longAfter: "Longão 22 km")
    )
    static let shared = WeekPageSharing(runs: true, load: true, readiness: true, nights: true, scores: true)
    static func week(_ sharing: WeekPageSharing = shared, isLast: Bool = true) -> PageSource { .week(day, review: weekReview, sharing: sharing, isLast: isLast) }

    static func info(goal: Double? = 2_520, start: String? = "07:00") -> RaceInfo {
        RaceInfo(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "Corrida Exemplo", day: day, distance: 10_000, goalSeconds: goal, priority: .a, city: "Cidade Exemplo", startTime: start)
    }

    static func summary(goal: Double? = 2_520) -> CompletedRaceSummary {
        let paces: [Double] = [243, 245, 248, 250, 254, 256, 252, 250, 249, 251]
        return CompletedRaceSummary(
            info: info(goal: goal), resultSeconds: paces.reduce(0, +), resultActivityId: 1, resultIsSuggestion: false, eveSeconds: 2_530, isPR: false,
            splits: paces.enumerated().map { RaceSplit(index: $0.offset, distance: 1_000, pace: $0.element, planned: 252) }, lesson: AnalysisColumns(negative: [], positive: [], expected: [])
        )
    }
    static let raceFacts = RacePageFacts(climbs: [6: 38], heartRates: [1: 160], sharesRun: true, sharesPrediction: true, sharesRecord: true, isRecent: true)

    static func eve(pace: Double = 252, hasCourse: Bool = true, daysBefore: Int = 1, target: StrategyTarget? = nil) -> EvePageInput {
        let today = day.adding(days: -daysBefore)
        return EvePageInput(
            info: info(), strategy: (0..<10).map { KmPlan(index: $0, pace: $0 == 5 ? 260 : pace, grade: $0 == 5 ? 0.038 : 0, label: "", manual: false) },
            hasCourse: hasCourse, prediction: 2_510,
            weeks: [BlockWeek(start: today.weekStart.adding(days: -7), km: 65, projected: false), BlockWeek(start: today.weekStart, km: 32, projected: false)], target: target, today: today
        )
    }

    static let evolution = evolution()
    static func evolution(week: Day = day, period: MetricPeriod = .plan, isOpening: Bool = true) -> EvolutionPageInput { EvolutionPageInput(
        week: week, period: period,
        indicators: [
            indicator(.racePrediction, "Previsão 10 km", then: 2_580, today: 2_500), indicator(.fitness, "Forma", then: 40, today: 47),
            IndicatorDumbbellData(
                kind: .zone2Pace, name: "Pace na Z2", then: 305, today: 297, goal: nil, lowerIsBetter: true, todayText: "4:57", windowed: true, deltaText: "8 s mais rápido",
                changeText: "8 s mais rápido", trend: .better, goalText: nil, goalPending: false
            ),
        ],
        volume: EvolutionVolumeSummary(recent: 60, bars: [56, 60, 64, 66, 10].enumerated().map { EvolutionVolumeBar(start: day.adding(days: $0.offset * 7), kilometers: $0.element) }),
        strengthWeeks: [EvolutionStrengthWeek(start: day, count: 2), EvolutionStrengthWeek(start: day.adding(days: 7), count: 1), EvolutionStrengthWeek(start: day.adding(days: 14), count: 0)],
        zoneShift: ZoneShift(now: [20, 58, 10, 9, 3], before: [20, 50, 15, 10, 5]),
        today: windowStart.adding(days: 69), windowStart: windowStart, firstWeek: windowStart, isOpening: isOpening
    ) }
    static let windowStart = day.adding(days: -56)

    private static func indicator(_ kind: IndicatorKind, _ name: String, then: Double, today: Double) -> IndicatorDumbbellData {
        IndicatorDumbbellData(
            kind: kind, name: name, then: then, today: today, goal: nil, lowerIsBetter: kind == .racePrediction, todayText: "", windowed: false, deltaText: nil,
            changeText: nil, trend: .same, goalText: nil, goalPending: false
        )
    }

    static let cycle = TrainerCycleReview(
        first: day, last: day.adding(days: 27), endedEarly: false,
        weeks: [60, 66, 75, 50].enumerated().map { TrainerCycleWeek(index: $0.offset + 1, start: day.adding(days: $0.offset * 7), doneMeters: $0.element * 1_000, plannedMeters: 70_000) },
        long: TrainerCycleCount(done: 3, total: 4), threshold: TrainerCycleCount(done: 4, total: 4), vo2: TrainerCycleCount(done: 0, total: 0), mediumLong: TrainerCycleCount(done: 0, total: 0),
        longestLongMeters: 22_000, longestLongPlannedMeters: 24_000, readinessFirst: 60, readinessLast: 66, lowReadinessDays: 3, extraLightWeeks: [], longsMissed: 1,
        predictions: [TrainerCycleChange(meters: 10_000, first: 2_550, last: 2_498)], raceSeconds: nil, goalSeconds: nil, verdict: .increase, reasons: [],
        currentStartMeters: 60_000, currentPeakMeters: 75_000, suggestedStartMeters: 63_000, suggestedPeakMeters: 80_000
    )

    static func reply(topics: [SummaryTopic]? = nil, parts: [String: String]? = nil) -> String {
        var body: [String: Any] = [:]
        if let topics { body["topics"] = topics.map { ["mark": $0.mark.rawValue, "title": $0.title, "detail": $0.detail] } }
        if let parts { body["parts"] = parts.map { ["part": $0.key, "text": $0.value] } }
        return String(decoding: (try? JSONSerialization.data(withJSONObject: body)) ?? Data(), as: UTF8.self)
    }

    static let weekParts = [
        "outcome": "Você fez 5 das 6 corridas e 58 dos 65 km. Só faltou a rodagem de quarta.",
        "body": "A prontidão média foi de 64. Isso pode indicar que você absorveu bem a semana.",
    ]
}
