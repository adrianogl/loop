import Foundation
import Testing
import LoopCore
@testable import Insights

@Suite struct TrainerLongPostponeTests {
    private let monday = Day(year: 2026, month: 11, day: 30)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private var saturday: Day { monday.adding(days: 5) }
    private var sunday: Day { monday.adding(days: 6) }
    private var postpone: TrainerLongPostpone { TrainerLongPostpone(from: saturday, to: sunday) }

    private func workout(_ offset: Int, _ kind: TrainerDayKind, meters: Double = 8_000, method: TrainerMethod? = nil) -> TrainerWorkout {
        TrainerWorkout(
            day: monday.adding(days: offset), kind: kind, title: "\(kind.rawValue) \(offset)", totalMeters: kind == .off ? 0 : meters,
            steps: [], rationale: "", method: method
        )
    }

    private func plan(sunday: TrainerDayKind = .off, nextMonday: TrainerDayKind = .easy) -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: TrainerEngine.defaultStructure,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230), weeks: [],
            workouts: [
                workout(0, .easy), workout(1, .threshold, method: .cruiseIntervals), workout(2, .easy), workout(3, .vo2max, method: .intervals),
                workout(4, .optionalEasy), workout(5, .long, meters: 20_000), workout(6, sunday),
                workout(7, nextMonday, method: nextMonday == .threshold ? .cruiseIntervals : nil), workout(12, .long, meters: 21_000), workout(13, .off),
            ],
            versions: []
        )
    }

    @Test func longOnSaturdayWithSundayInTheWeekCanBePostponed() {
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: monday, doneDays: []) == postpone)
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: saturday, doneDays: []) == postpone)
    }

    @Test func longMissedYesterdayCanStillGoToSunday() {
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: sunday, doneDays: []) == postpone)
    }

    @Test func postponeIsNotOfferedWhenTheLongPassedWasDoneOrSundayIsTaken() {
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: sunday.adding(days: 1), doneDays: []) == nil)
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: sunday, doneDays: [saturday]) == nil)
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: monday, doneDays: [saturday]) == nil)
        #expect(TrainerEngine.postponableLong(plan(), week: monday, today: monday, doneDays: [sunday]) == nil)
        #expect(TrainerEngine.postponableLong(plan(sunday: .race), week: monday, today: monday, doneDays: []) == nil)
        let postponed = TrainerEngine.postponeLong(plan(), postpone, now: now)
        #expect(TrainerEngine.postponableLong(postponed, week: monday, today: monday, doneDays: []) == nil)
    }

    @Test func postponeWithLongOnSundayHasNoNextDayInTheWeek() {
        var sundayLong = plan()
        sundayLong.workouts = sundayLong.workouts.map { item in
            var copy = item
            if item.day == saturday { copy.kind = .off }
            if item.day == sunday { copy.kind = .long }
            return copy
        }

        #expect(TrainerEngine.postponableLong(sundayLong, week: monday, today: monday, doneDays: []) == nil)
    }

    @Test func longThisWeekKeepsThePostponeAfterTheDayChangesForNextWeek() {
        var changed = plan()
        changed.dayPreference.longDay = 5

        #expect(TrainerEngine.postponableLong(changed, week: monday, today: monday, doneDays: []) == postpone)
    }

    @Test func longOnTheChosenDayFollowsThePlan() {
        var fridayLong = plan()
        fridayLong.dayPreference.longDay = 5
        fridayLong.workouts = fridayLong.workouts.map { item in
            var copy = item
            if item.day == monday.adding(days: 4) { copy.kind = .long }
            if item.day == saturday { copy.kind = .easy }
            return copy
        }

        #expect(TrainerEngine.postponableLong(fridayLong, week: monday, today: monday, doneDays: [])
            == TrainerLongPostpone(from: monday.adding(days: 4), to: saturday))
    }

    @Test func longOnSundayChosenInThePlanHasNoPostpone() {
        var sundayLong = plan()
        sundayLong.dayPreference.longDay = 7
        sundayLong.workouts = sundayLong.workouts.map { item in
            var copy = item
            if item.day == saturday { copy.kind = .off }
            if item.day == sunday { copy.kind = .long }
            return copy
        }

        #expect(TrainerEngine.postponableLong(sundayLong, week: monday, today: monday, doneDays: []) == nil)
    }

    @Test func markWithoutTheLongOnSundayIsIgnored() {
        var orphan = TrainerEngine.postponeLong(plan(), postpone, now: now)
        orphan = TrainerEngine.swapWorkouts(orphan, saturday, sunday, now: now)

        #expect(orphan.postponedLongs == [saturday])
        #expect(TrainerEngine.longPostpone(orphan, week: monday) == nil)
        #expect(TrainerEngine.restorableLong(orphan, week: monday, today: monday, doneDays: []) == nil)
        #expect(TrainerEngine.postponableLong(orphan, week: monday, today: monday, doneDays: []) == postpone)
        let again = TrainerEngine.postponeLong(orphan, postpone, now: now)
        #expect(again.postponedLongs == [saturday])
        #expect(TrainerEngine.longPostpone(again, week: monday) == postpone)
    }

    @Test func postponeSwapsSaturdayAndSundayOnlyThisWeek() throws {
        let before = plan()
        let after = TrainerEngine.postponeLong(before, postpone, now: now)

        #expect(after.workouts.first { $0.day == saturday }?.kind == .off)
        let moved = try #require(after.workouts.first { $0.day == sunday })
        #expect(moved.kind == .long)
        #expect(moved.totalMeters == 20_000)
        #expect(after.postponedLongs == [saturday])
        #expect(TrainerEngine.longPostpone(after, week: monday) == postpone)
        #expect(TrainerEngine.longPostpone(after, week: monday.adding(days: 7)) == nil)
        #expect(after.structure == before.structure)
        #expect(after.dayPreference.longDay == before.dayPreference.longDay)
        #expect(after.workouts.first { $0.day == monday.adding(days: 12) }?.kind == .long)
        #expect(after.workouts.first { $0.day == monday.adding(days: 13) }?.kind == .off)
        #expect(after.versions.last?.summary == "Longão de sáb 05/12 adiado para dom 06/12, só nesta semana.")
    }

    @Test func postponeMarkSurvivesEncoding() throws {
        let after = TrainerEngine.postponeLong(plan(), postpone, now: now)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let decoded = try decoder.decode(TrainerPlan.self, from: encoder.encode(after))

        #expect(decoded.postponedLongs == [saturday])
        let plain = try decoder.decode(TrainerPlan.self, from: encoder.encode(plan()))
        #expect(plain.postponedLongs.isEmpty)
    }

    @Test func restoreUndoesTheSwapAndClearsTheMark() {
        let before = plan()
        let after = TrainerEngine.postponeLong(before, postpone, now: now)

        #expect(TrainerEngine.restorableLong(after, week: monday, today: saturday, doneDays: []) == postpone)
        let restored = TrainerEngine.restoreLong(after, postpone, now: now)

        #expect(restored.workouts.first { $0.day == saturday }?.kind == .long)
        #expect(restored.workouts.first { $0.day == sunday }?.kind == .off)
        #expect(restored.postponedLongs.isEmpty)
        #expect(restored.versions.last?.summary == "Longão voltou para sáb 05/12.")
    }

    @Test func restoreIsNotOfferedAfterSaturdayOrOnceTheLongWasDone() {
        let after = TrainerEngine.postponeLong(plan(), postpone, now: now)

        #expect(TrainerEngine.restorableLong(after, week: monday, today: sunday, doneDays: []) == nil)
        #expect(TrainerEngine.restorableLong(after, week: monday, today: monday, doneDays: [sunday]) == nil)
        #expect(TrainerEngine.restorableLong(plan(), week: monday, today: monday, doneDays: []) == nil)
    }

    @Test func strongMondayAfterThePostponedLongWarns() throws {
        let warning = try #require(TrainerEngine.postponeWarning(plan: plan(nextMonday: .threshold), postpone: postpone, candidates: []))

        #expect(warning.title == "Limiar logo depois do longão")
        #expect(warning.text == "Com o longão de 20 km no domingo, o limiar na segunda vem no dia seguinte, sem recuperar. Se der, troque segunda com outro dia da semana.")
    }

    @Test func easyMondayAfterThePostponedLongDoesNotWarn() {
        #expect(TrainerEngine.postponeWarning(plan: plan(), postpone: postpone, candidates: []) == nil)
    }

    @Test func rebuildKeepsThePostponedWeekAndTheNextLongOnSaturday() throws {
        let history = TrainerHistory(runs: (1...4).flatMap { week -> [TrainerRun] in
            let start = monday.adding(days: -7 * week)
            return [
                TrainerRun(activityId: Int64(week * 10 + 1), day: start, meters: 8_000, seconds: 8 * 340, kind: .easy),
                TrainerRun(activityId: Int64(week * 10 + 2), day: start.adding(days: 1), meters: 10_000, seconds: 10 * 262, kind: .tempo),
                TrainerRun(activityId: Int64(week * 10 + 4), day: start.adding(days: 5), meters: Double(18 - week) * 1_000, seconds: Double(18 - week) * 335, kind: .long),
            ]
        }, predictions: [10_000: 2_580, 5_000: 1_230])
        let created = TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: TrainerEngine.defaultStructure, strength: [], history: history,
            today: monday, now: now
        )
        let week = try #require(TrainerEngine.postponableLong(created, week: monday, today: monday, doneDays: []))
        let postponed = TrainerEngine.postponeLong(created, week, now: now)

        let rebuilt = TrainerEngine.adjust(
            postponed, history: history, today: monday, now: now,
            trigger: .request(TrainerRequest(category: .other, text: "refaz", from: monday))
        )

        #expect(rebuilt.postponedLongs == [week.from])
        #expect(rebuilt.workouts.first { $0.day == week.to }?.kind == .long)
        #expect(rebuilt.workouts.first { $0.day == week.from }?.kind == .off)
        #expect(rebuilt.structure == created.structure)
        let nextLong = try #require(rebuilt.workouts.first { $0.kind == .long && $0.day.weekStart == monday.adding(days: 7) })
        #expect(nextLong.day == week.from.adding(days: 7))
    }
}
