import Foundation
import Testing
import LoopCore
@testable import Insights

@Suite struct TrainerHillsTests {
    private let start = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func plan(_ focus: TrainerFocus, weeks: Int = 12, runs: Int = 6, hills: Bool = true, continuous: Bool = true) -> TrainerPlan {
        let days = TrainerDayPreference(runs: runs, optional: false, offDays: [7], longDay: 6)
        let settings = TrainerCycleSettings(
            focus: focus, referenceMeters: 10_000, weeks: weeks, continuous: continuous, increaseMeters: 5_000, maximumPeakMeters: 95_000
        )
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Ciclo", cycle: settings), structure: TrainerEngine.suggestedStructure(days), strength: [],
            history: TrainerHistory(runs: []), today: start, now: now, startMeters: 60_000, peakMeters: 70_000, dayPreference: days,
            paceOverrides: [.easy: 300, .long: 300, .threshold: 250], hills: hills
        )
    }

    private func racePlan(hills: Bool) -> TrainerPlan {
        TrainerEngine.create(
            target: TrainerTarget(kind: .race, name: "Meia", date: start.adding(days: 12 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700),
            structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: []), today: start, now: now,
            startMeters: 60_000, peakMeters: 75_000, hills: hills
        )
    }

    private func weeks(_ plan: TrainerPlan, _ variant: TrainerVariant) -> [Int] {
        plan.workouts.filter { $0.variant == variant }.compactMap { plan.week(covering: $0.day)?.index }
    }

    @Test func eachFocusPlacesItsHills() {
        #expect(weeks(plan(.performance), .hills) == [1, 3])
        #expect(weeks(plan(.performance, weeks: 8), .hills) == [1])
        #expect(weeks(plan(.volume), .hillSprints) == [1, 3])
        #expect(weeks(plan(.maintenance, weeks: 8), .hills) == [2, 6])
        #expect(weeks(plan(.comeback, weeks: 8), .hillSprints) == [5, 7])
        for focus in [TrainerFocus.performance, .maintenance] { #expect(weeks(plan(focus), .hillSprints).isEmpty) }
        for focus in [TrainerFocus.volume, .comeback] { #expect(weeks(plan(focus), .hills).isEmpty) }
    }

    @Test func turningHillsOffKeepsThePlanFlat() {
        for focus in TrainerFocus.allCases {
            let flat = plan(focus, hills: false)
            #expect(weeks(flat, .hills).isEmpty && weeks(flat, .hillSprints).isEmpty)
            #expect(flat.weeks.map(\.targetMeters) == plan(focus).weeks.map(\.targetMeters))
        }
        #expect(!weeks(racePlan(hills: true), .hills).isEmpty)
        #expect(weeks(racePlan(hills: false), .hills).isEmpty)
    }

    @Test(arguments: 3...7)
    func everyWeekHasAtMostOneHillDayAndKeepsItsVolume(runs: Int) {
        for focus in TrainerFocus.allCases {
            let hilly = plan(focus, runs: min(runs, 6))
            let all = weeks(hilly, .hills) + weeks(hilly, .hillSprints)
            #expect(Set(all).count == all.count)
            for workout in hilly.workouts where !workout.steps.isEmpty && workout.variant == .hillSprints {
                let total = workout.steps.reduce(0.0) { $0 + Double($1.repeats) * $1.meters }
                #expect(total == workout.totalMeters)
            }
        }
    }

    @Test func aHillRunIsAnEasyRunAwayFromTheThresholdAndTheLongRun() throws {
        let plan = plan(.volume)
        let run = try #require(plan.workouts.first { $0.variant == .hillSprints })
        let week = plan.workouts.filter { $0.day.isoWeekStart == run.day.isoWeekStart }
        let threshold = try #require(week.first { $0.kind == .threshold })
        let work = try #require(run.steps.first { $0.kind == .work })

        #expect(run.kind == .easy)
        #expect(run.title.hasPrefix("Rodagem com subidas "))
        #expect(threshold.day.days(until: run.day) >= 2)
        #expect(week.first { $0.day == run.day.adding(days: 1) }?.kind != .long)
        #expect(work.repeats == 6 && work.meters == 100 && work.paceLow == nil)
        #expect(!week.contains { $0.variant == .strides })
        #expect(TrainerZones.mainZone(of: run) == 2)
    }

    @Test func reviewListsTheHillRunOutsideTheStrongSessions() {
        let volume = TrainerEngine.cycleSummaries(plan(.volume))

        #expect(volume.map { $0.hillRun != nil } == [true, false, true] + Array(repeating: false, count: 9))
        #expect(volume.first?.hillRun == "Rodagem com 6 × 100 m em subida")
        #expect(volume.allSatisfy { $0.sessions.count == 1 })
    }

    @Test func editingTurnsHillsOffWithoutTouchingTheRest() throws {
        let current = plan(.performance)
        let volumes = TrainerEngine.volumes(of: current, history: TrainerHistory(runs: []), today: start)
        let edit = try #require(TrainerEngine.makeEdit(
            for: current, target: current.target, startMeters: volumes.start, peakMeters: volumes.peak, structure: current.structure,
            strength: [], longMode: current.longMode, paceOverrides: current.paceOverrides, history: TrainerHistory(runs: []), today: start, hills: false
        ))
        let edited = TrainerEngine.applyEdit(current, edit: edit, history: TrainerHistory(runs: []), today: start, now: now)

        #expect(edit == TrainerEdit(hills: false))
        #expect(!edited.hills)
        #expect(edited.workouts.filter { $0.day > start && $0.variant == .hills }.isEmpty)
        #expect(edited.versions.last?.changes.contains { $0.title == "Subidas" && $0.after == "desligadas" } == true)
    }

    @Test func plansSavedWithoutTheOptionKeepHillsOn() throws {
        var saved = plan(.performance)
        saved.next = TrainerNextPlan(
            start: start.adding(days: 14), target: saved.target, structure: saved.structure, dayPreference: saved.dayPreference,
            startMeters: 60_000, peakMeters: 70_000
        )
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        var next = try #require(json["next"] as? [String: Any])
        #expect(json["hills"] == nil)
        next["hills"] = nil
        json["next"] = next
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded == saved)

        saved.hills = false
        saved.next?.hills = false
        #expect(try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(saved)) == saved)
    }

    @Test func aRenewedCycleKeepsTheChoice() throws {
        var current = plan(.performance, weeks: 8, hills: false)
        for index in 1...8 {
            let week = try #require(current.weeks.first { $0.index == index })
            current = TrainerEngine.adjust(
                current, history: TrainerHistory(runs: []), today: week.start.adding(days: 7), now: now, trigger: .weekEnded(index)
            )
        }
        #expect(current.cycleNumber == 2)
        #expect(!current.hills)
        #expect(weeks(current, .hills).isEmpty)
    }

    @Test func savedPlanGetsHillsWhenTheRulesChange() throws {
        var saved = plan(.performance, hills: false)
        saved.hills = true
        saved.weeks = saved.weeks.map { week in
            var week = week
            week.hills = true
            return week
        }
        saved.rulesVersion = 6
        let refreshed = try #require(TrainerEngine.refreshingRules(saved, history: TrainerHistory(runs: []), today: start, now: now))
        #expect(weeks(refreshed, .hills).contains(3))
    }

    @Test func aHillSessionLeavesTheVo2RaiseForTheNextPacedWorkout() throws {
        var current = plan(.performance)
        let hill = try #require(current.workouts.first { $0.variant == .hills })
        let reps = current.workouts.filter { $0.variant == .shortReps }
        let source = try #require(reps.first)
        let range = try #require(source.paceLow)
        var history = TrainerHistory(runs: [])
        for offset in [14, 7] {
            var done = source
            done.day = start.adding(days: -offset)
            current.workouts.append(done)
            history.runs.append(TrainerRun(
                activityId: Int64(offset), day: done.day, meters: done.totalMeters, seconds: 2_400, kind: .intervals, activeOnTarget: 8, activeTotal: 8,
                blocksPaceSeconds: range
            ))
        }
        current.workouts.sort { $0.day < $1.day }
        #expect(TrainerEngine.qualityRaise(
            .vo2max, past: current.workouts.filter { $0.day <= start }, history: history, today: start, plan: current
        ) != nil)

        current.rulesVersion = 6
        let refreshed = try #require(TrainerEngine.refreshingRules(current, history: history, today: start, now: now))
        let after = try #require(refreshed.workouts.first { $0.day == hill.day })
        #expect(after.variant == .hills)
        #expect(!after.rationale.contains("mais rápido"))

        history.runs.append(TrainerRun(activityId: 99, day: hill.day, meters: hill.totalMeters, seconds: 1_800, kind: .intervals))
        #expect(TrainerEngine.qualityRaise(
            .vo2max, past: current.workouts.filter { $0.day <= hill.day }, history: history, today: hill.day, plan: current
        ) != nil)
    }

    @Test func aLoweredHillSessionDoesNotAskForStandingRest() throws {
        let plan = plan(.performance)
        let week = try #require(plan.weeks.first { $0.index == 3 })
        let session = TrainerEngine.qualitySession(
            .vo2max, week: week, weeks: plan.weeks, target: plan.target, paces: plan.paces, lowered: true
        )
        let text = TrainerEngineText.qualityRationale(
            kind: .vo2max, title: "Subidas 6 × 200 m", session: session, week: week, previousStatus: nil,
            miss: TrainerQualityMiss(kind: .vo2max, day: start, onTarget: 2, total: 5), basis: TrainerEngineText.hillsBasis, restSeconds: 120
        )

        #expect(session.variant == .hills && session.blocks.first?.repeats == 6)
        #expect(!text.contains("parado"))
        #expect(text.contains("menos repetições"))
    }
}
