import Foundation
import Testing
import LoopCore
@testable import GarminAPI

private let calendarJSON = """
{"calendarItems":[
 {"itemType":"workout","date":"2026-11-13","title":"Intervalado 5x1000","workoutId":10,"sportTypeKey":"running"},
 {"itemType":"workout","date":"2026-11-13","title":"Intervalado 5x1000","workoutId":10,"sportTypeKey":"running"},
 {"itemType":"workout","date":"2026-11-12","title":"Natação","workoutId":11,"sportTypeKey":"swimming"},
 {"itemType":"workout","date":"2026-11-20","title":"Fora da semana","workoutId":12,"sportTypeKey":"running"},
 {"itemType":"activity","date":"2026-11-10","title":"Corrida","sportTypeKey":"running"}
]}
"""

private let workoutJSON = """
{"workoutId":10,"workoutName":"Intervalado 5x1000","estimatedDistanceInMeters":9800,"estimatedDurationInSecs":3300,
 "workoutSegments":[{"workoutSteps":[
  {"type":"ExecutableStepDTO","stepType":{"stepTypeKey":"warmup"},"endCondition":{"conditionTypeKey":"time"},"endConditionValue":900,
   "targetType":{"workoutTargetTypeKey":"pace.zone"},"targetValueOne":2.6315,"targetValueTwo":2.8571},
  {"type":"RepeatGroupDTO","numberOfIterations":5,"workoutSteps":[
   {"type":"ExecutableStepDTO","stepType":{"stepTypeKey":"interval"},"endCondition":{"conditionTypeKey":"distance"},"endConditionValue":1000,
    "targetType":{"workoutTargetTypeKey":"pace.zone"},"targetValueOne":4.0,"targetValueTwo":4.1666},
   {"type":"ExecutableStepDTO","stepType":{"stepTypeKey":"recovery"},"endCondition":{"conditionTypeKey":"time"},"endConditionValue":120,
    "targetType":{"workoutTargetTypeKey":"no.target"}}
  ]},
  {"type":"ExecutableStepDTO","stepType":{"stepTypeKey":"cooldown"},"endCondition":{"conditionTypeKey":"time"},"endConditionValue":600,
   "targetType":{"workoutTargetTypeKey":"heart.rate.zone"},"zoneNumber":2}
 ]}]}
"""

@Suite struct PlannedWorkoutsTests {
    @Test func readsTheProviderOfTheWorkout() throws {
        let json = #"{"workoutId":40,"workoutName":"Corrida fácil","workoutProvider":"Treinus"}"#
        let dto = try JSONDecoder().decode(WorkoutDTO.self, from: Data(json.utf8))

        #expect(PlannedWorkouts.workout(dto, day: "2026-11-23", fallbackTitle: nil).provider == "Treinus")
    }

    @Test func dropsWorkoutsFromIgnoredProviders() {
        let advisory = PlannedWorkout(id: 1, day: "2026-11-23", title: "Corrida fácil", estimatedSeconds: nil, estimatedMeters: nil, steps: [], provider: "Treinus")
        let own = PlannedWorkout(id: 2, day: "2026-11-23", title: "trAIning · Rodagem", estimatedSeconds: nil, estimatedMeters: nil, steps: [])

        #expect(PlannedWorkouts.visible([advisory, own], ignoring: [PlannedWorkouts.advisoryProvider]).map(\.id) == [2])
        #expect(PlannedWorkouts.visible([advisory, own], ignoring: []).map(\.id) == [1, 2])
    }

    @Test func keepsOnlyRunWorkoutsInsideTheWeekOnce() throws {
        let items = try JSONDecoder().decode(CalendarDTO.self, from: Data(calendarJSON.utf8)).calendarItems
        let runs = PlannedWorkouts.runItems(items, from: Day(year: 2026, month: 11, day: 9), through: Day(year: 2026, month: 11, day: 15))
        #expect(runs.map(\.workoutId) == [10])
    }

    @Test func parsesStepsRepeatsAndTargets() throws {
        let dto = try JSONDecoder().decode(WorkoutDTO.self, from: Data(workoutJSON.utf8))

        let workout = PlannedWorkouts.workout(dto, day: "2026-11-13", fallbackTitle: nil)

        #expect(workout.title == "Intervalado 5x1000")
        #expect(workout.estimatedMeters == 9_800)
        #expect(workout.steps.count == 3)
        let warmup = workout.steps[0]
        #expect(warmup.kind == .warmup)
        #expect(warmup.seconds == 900)
        guard case .pace(let fastest, let slowest) = warmup.target else { Issue.record("sem alvo de pace"); return }
        #expect(abs(fastest - 350) < 1)
        #expect(abs(slowest - 380) < 1)
        #expect(workout.steps[1].repeats == 5)
        #expect(workout.steps[1].children.map(\.kind) == [.active, .recovery])
        #expect(workout.steps[1].children[0].meters == 1_000)
        #expect(workout.steps[1].children[1].target == nil)
        #expect(workout.steps[2].target == .zone(2))
        #expect(workout.steps.flatMap(\.flattened).count == 12)
    }

    @Test func estimatesDistanceWhenGarminSendsOnlySteps() throws {
        let json = """
        {"workoutId":30,"workoutName":"Rodagem 40 min","workoutSegments":[{"workoutSteps":[
         {"type":"ExecutableStepDTO","stepType":{"stepTypeKey":"warmup"},"endCondition":{"conditionTypeKey":"time"},"endConditionValue":600},
         {"type":"ExecutableStepDTO","stepType":{"stepTypeKey":"interval"},"endCondition":{"conditionTypeKey":"time"},"endConditionValue":1800,
          "targetType":{"workoutTargetTypeKey":"pace.zone"},"targetValueOne":3.0303,"targetValueTwo":3.3333},
         {"type":"ExecutableStepDTO","stepType":{"stepTypeKey":"cooldown"},"endCondition":{"conditionTypeKey":"distance"},"endConditionValue":1000}
        ]}]}
        """
        let dto = try JSONDecoder().decode(WorkoutDTO.self, from: Data(json.utf8))

        let workout = PlannedWorkouts.workout(dto, day: "2026-11-14", fallbackTitle: nil)

        let meters = try #require(workout.estimatedMeters)
        #expect(abs(meters - (600.0 / 360 * 1000 + 1800.0 / 315 * 1000 + 1000)) < 5)
        let seconds = try #require(workout.estimatedSeconds)
        #expect(abs(seconds - (600 + 1800 + 375)) < 2)
    }

    @Test func keepsGarminEstimateWhenPresent() throws {
        let dto = try JSONDecoder().decode(WorkoutDTO.self, from: Data(workoutJSON.utf8))
        #expect(PlannedWorkouts.workout(dto, day: "2026-11-13", fallbackTitle: nil).estimatedMeters == 9_800)
    }

    @Test func scheduledIdsCoverEveryMonthOfTheRangeAndOnlyWorkouts() throws {
        let items = try JSONDecoder().decode(CalendarDTO.self, from: Data(calendarJSON.utf8)).calendarItems
        let ids = PlannedWorkouts.workoutIds(items, from: Day(iso: "2026-11-12")!, through: Day(iso: "2026-11-13")!)
        #expect(ids == [10, 11])
        #expect(PlannedWorkouts.months(from: Day(iso: "2026-11-22")!, through: Day(iso: "2027-02-01")!).map { "\($0.0)-\($0.1)" }
            == ["2026-11", "2026-12", "2027-1", "2027-2"])
    }
}
