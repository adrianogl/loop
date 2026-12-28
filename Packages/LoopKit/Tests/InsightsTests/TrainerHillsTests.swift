import Foundation
import Testing
import LoopCore
@testable import Insights

@Suite struct TrainerHillsTests {
    private let start = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func plan(
        _ focus: TrainerFocus, weeks: Int = 12, runs: Int = 6, hills: Bool = true, continuous: Bool = true, outAndBack: Bool = false
    ) -> TrainerPlan {
        let days = TrainerDayPreference(runs: runs, optional: false, offDays: [7], longDay: 6)
        let settings = TrainerCycleSettings(
            focus: focus, referenceMeters: 10_000, weeks: weeks, continuous: continuous, increaseMeters: 5_000, maximumPeakMeters: 95_000
        )
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Ciclo", cycle: settings), structure: TrainerEngine.suggestedStructure(days), strength: [],
            history: TrainerHistory(runs: []), today: start, now: now, startMeters: 60_000, peakMeters: 70_000, dayPreference: days,
            paceOverrides: [.easy: 300, .long: 300, .threshold: 250], outAndBack: outAndBack, hills: hills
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
                #expect(total + 100 == workout.totalMeters)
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

    private func stepsMeters(_ workout: TrainerWorkout) -> Double {
        workout.steps.reduce(0.0) { $0 + Double($1.repeats) * $1.meters }
    }

    private func hillSession(_ repeats: Int) -> TrainerQualitySession {
        TrainerQualitySession(
            kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: repeats, meters: 200)], closing: false, variant: .hills
        )
    }

    @Test func everyClimbCountsItsDescentWhileTheSavedStepsKeepOneLess() throws {
        for current in [plan(.performance), plan(.maintenance, weeks: 8), racePlan(hills: true)] {
            let hill = try #require(current.workouts.first { $0.variant == .hills })
            let work = try #require(hill.steps.first { $0.kind == .work })
            let descent = try #require(hill.steps.first { $0.kind == .recovery })
            let warmup = try #require(hill.steps.first { $0.kind == .warmup })

            #expect(descent.repeats == work.repeats - 1 && descent.meters == work.meters && descent.restSeconds == nil)
            #expect(TrainerEngine.lastDescent(of: hill) == TrainerStep(kind: .recovery, meters: work.meters))
            #expect(hill.totalMeters == warmup.meters + Double(2 * work.repeats) * work.meters)
            #expect(stepsMeters(hill) + work.meters == hill.totalMeters)
            #expect(hill.title == "Subidas \(TrainerEngineText.kilometers(hill.totalMeters))")
        }
    }

    @Test func eightClimbsOfTwoHundredMetersMakeSixPointTwoKilometers() {
        let session = hillSession(8)
        let workout = TrainerEngine.qualityWorkout(day: start, session: session, paces: plan(.performance).paces, lowered: false, rationale: "")

        #expect(TrainerEngine.qualityMeters(session) == 6_200)
        #expect(TrainerEngine.qualityBudgetMeters(session) == 6_000)
        #expect(workout.totalMeters == 6_200 && workout.title == "Subidas 6,2 km")
        #expect(workout.steps == [
            TrainerStep(kind: .warmup, meters: 3_000, paceLow: workout.steps[0].paceLow, paceHigh: workout.steps[0].paceHigh),
            TrainerStep(kind: .work, repeats: 8, meters: 200, method: .intervals),
            TrainerStep(kind: .recovery, repeats: 7, meters: 200),
        ])
    }

    @Test(arguments: [4, 6, 8])
    func anOutAndBackHillSessionKeepsTheBudgetItHadBeforeTheLastDescent(repeats: Int) throws {
        let session = TrainerEngine.turned(hillSession(repeats))
        let workout = TrainerEngine.qualityWorkout(day: start, session: session, paces: plan(.performance).paces, lowered: false, rationale: "")
        let withoutLastDescent = 3_000 + Double(2 * repeats - 1) * 200
        let turn = try #require(TrainerEngine.turnGap(ends: TrainerEngine.repEnds(session), total: withoutLastDescent))

        #expect(session.turnAfterRep != nil)
        #expect(TrainerEngine.qualityBudgetMeters(session) == withoutLastDescent + abs(turn.gap))
        #expect(TrainerEngine.qualityBudgetMeters(session) == TrainerEngine.qualityMeters(session))
        #expect(workout.totalMeters == TrainerEngine.qualityMeters(session))
        #expect(stepsMeters(workout) + 200 == workout.totalMeters)
        #expect(TrainerEngine.lastDescent(of: workout)?.meters == 200)
        #expect(workout.steps.filter { $0.turnsAfter == true }.count == 1)
    }

    @Test(arguments: [false, true])
    func theLastDescentAddsOnlyItsOwnMetersToTheWeek(outAndBack: Bool) throws {
        for focus in TrainerFocus.allCases {
            let current = plan(focus, weeks: 8, outAndBack: outAndBack)
            let flat = plan(focus, weeks: 8, hills: false, outAndBack: outAndBack)
            for week in current.weeks {
                let workouts = current.workouts.filter { $0.day.isoWeekStart == week.start }
                let total = workouts.reduce(0.0) { $0 + $1.totalMeters }
                let target = try #require(week.targetMeters)
                if let hill = workouts.first(where: { $0.variant == .hills }) {
                    let climbs = hill.steps.filter { $0.kind == .work }.map(\.repeats).reduce(0, +)
                    let session = outAndBack ? TrainerEngine.turned(hillSession(climbs)) : hillSession(climbs)
                    let extra = hill.totalMeters - TrainerEngine.qualityBudgetMeters(session)
                    #expect(extra == (outAndBack ? 0 : 200))
                    #expect(total == week.plannedMeters)
                    if !outAndBack { #expect(total == target + extra) }
                    #expect(workouts.filter { $0.kind == .easy || $0.kind == .long }.allSatisfy { $0.totalMeters.truncatingRemainder(dividingBy: 1_000) == 0 })
                }
                if workouts.contains(where: { $0.variant == .hillSprints }) {
                    let plain = flat.workouts.filter { $0.day.isoWeekStart == week.start }
                    #expect(workouts.map(\.totalMeters) == plain.map(\.totalMeters))
                }
            }
        }
    }

    @Test func theHillRunCountsTheWalkBackAfterEveryClimb() throws {
        let run = try #require(plan(.volume).workouts.first { $0.variant == .hillSprints })

        #expect(run.steps.map(\.kind) == [.steady, .work, .recovery])
        #expect(run.steps.map(\.repeats) == [1, 6, 5])
        #expect(run.steps.map(\.meters) == [run.totalMeters - 1_200, 100, 100])
        #expect(TrainerEngine.lastDescent(of: run) == TrainerStep(kind: .recovery, meters: 100))
        #expect(run.totalMeters.truncatingRemainder(dividingBy: 1_000) == 0)
    }

    @Test func anOutAndBackHillRunTurnsAtHalfOfTheWholeDay() throws {
        let run = try #require(plan(.volume, outAndBack: true).workouts.first { $0.variant == .hillSprints })
        let turn = try #require(run.steps.first { $0.turnsAfter == true })

        #expect(turn.kind == .steady && turn.meters == run.totalMeters / 2)
        #expect(stepsMeters(run) + 100 == run.totalMeters)
    }

    @Test func onlyHillDaysHaveALastDescent() {
        for current in [plan(.performance), plan(.volume), racePlan(hills: true)] {
            for workout in current.workouts where workout.variant != .hills && workout.variant != .hillSprints {
                #expect(TrainerEngine.lastDescent(of: workout) == nil)
            }
        }
    }

    @Test func theEstimatedTimeCountsEveryDescent() throws {
        let distance = { (workout: TrainerWorkout) in
            TrainerEngine.timedParts(workout, fallback: nil).reduce(0.0) { total, item in
                if case .distance(let meters, _) = item.part { return total + meters }
                return total
            }
        }
        let hill = try #require(plan(.performance).workouts.first { $0.variant == .hills })
        let run = try #require(plan(.volume).workouts.first { $0.variant == .hillSprints })

        #expect(distance(hill) == hill.totalMeters)
        #expect(distance(run) == run.totalMeters)
        #expect(TrainerEngine.timedParts(run, fallback: nil).last?.part == .distance(meters: 100, pace: TrainerEngine.walkBand))
    }

    @Test func editingAHillRunKeepsTheLastWalkInTheTotal() throws {
        let run = try #require(plan(.volume).workouts.first { $0.variant == .hillSprints })
        var draft = try #require(TrainerEngine.draft(of: run))
        draft.totalMeters = run.totalMeters + 2_000
        let edited = TrainerEngine.applying(draft, to: run)

        #expect(edited.totalMeters == run.totalMeters + 2_000)
        #expect(stepsMeters(edited) + 100 == edited.totalMeters)
    }

    @Test func aPlanSavedWithTheOldTotalGetsTheLastDescentFromTodayOn() throws {
        var saved = plan(.performance)
        let hills = saved.workouts.filter { $0.variant == .hills }
        let first = try #require(hills.first)
        let second = try #require(hills.last)
        #expect(first.day < second.day)
        saved.workouts = saved.workouts.map { workout in
            guard workout.variant == .hills else { return workout }
            var old = workout
            old.totalMeters = stepsMeters(workout)
            old.title = "Subidas \(TrainerEngineText.kilometers(old.totalMeters))"
            return old
        }
        saved.rulesVersion = 9
        let done = try #require(saved.workouts.first { $0.day == first.day })
        let today = first.day.adding(days: 1)
        let history = TrainerHistory(runs: [
            TrainerRun(activityId: 1, day: first.day, meters: done.totalMeters, seconds: 2_400, kind: .intervals)
        ])
        let refreshed = try #require(TrainerEngine.refreshingRules(saved, history: history, today: today, now: now))

        #expect(refreshed.workouts.first { $0.day == first.day } == done)
        let next = try #require(refreshed.workouts.first { $0.day == second.day })
        #expect(next.variant == .hills)
        #expect(next.steps == second.steps)
        #expect(next.totalMeters == second.totalMeters && next.title == second.title)
        #expect(next.totalMeters == stepsMeters(next) + 200)
        #expect(refreshed.rulesVersion == TrainerEngineConstants.prescriptionRulesVersion)
        #expect(TrainerEngine.refreshingRules(refreshed, history: history, today: today, now: now) == nil)
    }
}
