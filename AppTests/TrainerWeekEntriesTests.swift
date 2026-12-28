import Foundation
import Insights
import LoopCore
import Storage
import Testing
@testable import loop

@Suite struct TrainerWeekEntriesTests {
    private static let monday = Day(year: 2026, month: 12, day: 28)

    private func line(_ name: String, source: TrainerStrengthSource = .trainer, activity: Int64? = nil) -> TrainerStrengthLine {
        TrainerStrengthLine(id: UUID(), name: name, isDone: activity != nil, source: source, activityId: activity)
    }

    private func row(_ offset: Int = 0, _ kind: TrainerDayKind = .easy, strength: [TrainerStrengthLine] = []) -> TrainerDayRow {
        TrainerDayRow(
            workout: TrainerWorkout(day: Self.monday.adding(days: offset), kind: kind, title: "", totalMeters: 10_000, steps: [], rationale: ""),
            status: .planned, run: nil, isChanged: false, strength: strength
        )
    }

    private func done(_ id: Int64, _ offset: Int = 0, isStrength: Bool = true, seconds: Double = 1_920) -> WorkoutRowData {
        var row = WorkoutRowData(
            activityId: id, title: "Treino", names: [], dayIso: Self.monday.adding(days: offset).iso, dateText: "", distanceText: nil, durationText: nil,
            paceText: nil, hasPrescription: false, score: nil, kilometers: nil, zoneShares: [], weekStart: Self.monday
        )
        row.isStrength = isStrength
        row.movingSeconds = seconds
        return row
    }

    private func lane(_ entry: TrainerWeekEntry, minutes: Int? = nil, adjusted: String? = nil) throws -> TrainerWeekStrengthLaneData {
        TrainerWeekBoardText.strengthLane(try #require(entry.strength), today: Self.monday, preview: TrainerWeekStrengthPreview(minutes: minutes, adjustedName: adjusted))
    }

    @Test func plannedStrengthComesRightBelowTheRunOfTheDay() throws {
        let strength = line("Pernas")
        let entries = TrainerWeekEntries.entries(rows: [row(strength: [strength]), row(1)], done: [])
        #expect(entries.map(\.id) == ["plano-2026-12-28", "forca-2026-12-28-\(strength.id)", "plano-2026-12-29"])
        #expect(TrainerWeekPaneText.route(entries[1]) == .strengthDay("2026-12-28", strength.id))
        let lane = try lane(entries[1], minutes: 26)
        #expect(lane == TrainerWeekStrengthLaneData(isToday: true, hidesTopLine: true, name: "Pernas", time: "26 min"))
        #expect(TrainerWeekBoardText.strengthLabel(lane) == "Força, Pernas, 26 min")
        #expect(try self.lane(entries[1]).time == nil)
        #expect(try self.lane(entries[1], minutes: 15, adjusted: "Mobilidade e core").name == "Mobilidade e core")
    }

    @Test func plannedAndDoneStrengthBecomeOneLine() throws {
        let strength = line("Pernas", activity: 9)
        let entries = TrainerWeekEntries.entries(rows: [row(strength: [strength])], done: [done(9), done(1, isStrength: false)])
        #expect(entries.map(\.id) == ["plano-feito-2026-12-28", "forca-2026-12-28-\(strength.id)"])
        #expect(TrainerWeekPaneText.route(entries[1]) == .workout(9))
        let lane = try lane(entries[1], minutes: 26)
        #expect(lane.isDone)
        #expect(lane.time == "32 min")
        #expect(TrainerWeekBoardText.strengthLabel(lane) == "Força, Treino, 32 min, feito")
        #expect(lane.sets == nil)
    }

    @Test func doneStrengthShowsTheHeartRateOfTheActivity() throws {
        let record = ActivityRecord(activityId: 9, typeKey: "strength_training", name: "Treino", start: TrainerWeekBoard.date(Self.monday).addingTimeInterval(64_800), distance: nil, duration: 1_920)
        record.averageHR = 103.6
        let sets = TrainerWeekStrengthSets(setsByExercise: [2], total: 2, exercises: 1)
        let strength = TrainerWeekStrength(dayIso: Self.monday.iso, activity: WorkoutListModel.row(record))
        let lane = TrainerWeekBoardText.strengthLane(strength, today: Self.monday, preview: TrainerWeekStrengthPreview(sets: sets))
        #expect(lane.heartRate == "FC 104")
        #expect(TrainerWeekBoardText.strengthLabel(lane) == "Força, Treino, 32 min, 2 séries, 1 exercício, FC 104, feito")
    }

    @Test func mfitAndPlanKeepTwoLinesAndOnlyTheDoneOneIsChecked() {
        let entries = TrainerWeekEntries.entries(rows: [row(strength: [line("Treino B", source: .mfit, activity: 9), line("Pernas")])], done: [done(9)])
        #expect(entries.compactMap { $0.strength?.name } == ["Treino B", "Pernas"])
        #expect(entries.compactMap { $0.strength?.isDone } == [true, false])
    }

    @Test func activityThatDoesNotCountForThePlanKeepsItsOwnLine() {
        let entries = TrainerWeekEntries.entries(rows: [row(strength: [line("Pernas")])], done: [done(9, seconds: 300)])
        #expect(entries.compactMap { $0.strength?.name } == ["Pernas", "Treino"])
        #expect(entries.compactMap { $0.strength?.isDone } == [false, true])
    }

    @Test func restDayKeepsTheRestLineAboveTheStrength() {
        let entries = TrainerWeekEntries.entries(rows: [row(0, .off, strength: [line("Pernas")])], done: [])
        #expect(entries.count == 2)
        #expect(entries[0].workout?.isRest == true)
        #expect(entries[1].strength?.showsDate == false)
    }

    @Test func runOnARestDayKeepsThePlannedStrength() {
        let entries = TrainerWeekEntries.entries(rows: [row(0, .off, strength: [line("Pernas")])], done: [done(1, isStrength: false)])
        #expect(entries.map(\.id).first == "feito-1")
        #expect(entries.last?.strength?.name == "Pernas")
    }

    @Test func strengthWithoutPlanAppearsBelowTheDayAndShowsTheDateOnlyWhenAlone() {
        let entries = TrainerWeekEntries.entries(rows: [row()], done: [done(9), done(10, 1)])
        #expect(entries.map(\.id) == ["plano-2026-12-28", "forca-2026-12-28-9", "forca-2026-12-29-10"])
        #expect(entries.compactMap { $0.strength?.showsDate } == [false, true])
        #expect(TrainerWeekPaneText.route(entries[1]) == .workout(9))
    }

    @Test func splitTellsTheRunFromTheStrengthOfTheSameDay() {
        let strength = line("Pernas")
        let entries = TrainerWeekEntries.entries(rows: [row(strength: [strength]), row(1)], done: [])
        func selected(_ route: TrainerRoute) -> [Bool?] {
            TrainerWeekPaneText.rows(entries, selected: route, today: Self.monday, difficulty: nil).map(\.isSelected)
        }
        #expect(selected(.day("2026-12-28")) == [true, false, false])
        #expect(selected(.strengthDay("2026-12-28", strength.id)) == [false, true, false])
        let rows = TrainerWeekPaneText.rows(entries, selected: .strengthDay("2026-12-28", strength.id), today: Self.monday, difficulty: nil)
        guard case .workout(let next) = rows[2].content else {
            Issue.record("a linha seguinte deveria ser a corrida de terça")
            return
        }
        #expect(next.hidesTopLine)
    }

    @Test func choiceFollowsTheStrengthWhenItIsDoneAndFallsBackInAnotherWeek() {
        var strength = line("Pernas")
        let choice = TrainerRoute.strengthDay("2026-12-29", strength.id)
        func selection(_ entries: [TrainerWeekEntry]) -> TrainerRoute? {
            TrainerWeekSplitRule.selection(choice, entries: entries, today: Self.monday, next: nil, closed: nil)
        }
        let planned = TrainerWeekEntries.entries(rows: [row(), row(1, strength: [strength])], done: [])
        #expect(selection(planned) == choice)
        #expect(TrainerWeekSplitRule.settled(choice, entries: planned) == choice)
        strength = TrainerStrengthLine(id: strength.id, name: "Pernas", isDone: true, source: .trainer, activityId: 9)
        let finished = TrainerWeekEntries.entries(rows: [row(), row(1, strength: [strength])], done: [done(9, 1)])
        #expect(selection(finished) == .workout(9))
        #expect(TrainerWeekSplitRule.settled(choice, entries: finished) == .workout(9))
        #expect(selection(TrainerWeekEntries.entries(rows: [row()], done: [])) == .day("2026-12-28"))
    }

    @Test func mfitSessionFindsItsWorkout() throws {
        let program = TrainerStrengthLaneFixtures.program
        let session = try #require(TrainerStrengthLaneFixtures.mfitSessions.first)
        #expect(TrainerMFITStrength.workout(session.id, in: StrengthProgramCache(program: program, known: []))?.id == 7)
        #expect(TrainerMFITStrength.workout(session.id, in: StrengthProgramCache(program: nil, known: program.workouts))?.id == 7)
        #expect(TrainerMFITStrength.workout(UUID(), in: StrengthProgramCache(program: program, known: [])) == nil)
    }
}
