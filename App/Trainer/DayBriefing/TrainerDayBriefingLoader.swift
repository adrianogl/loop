import Foundation
import GarminAPI
import Insights
import LoopCore
import SwiftData

@MainActor
enum TrainerDayBriefingLoader {
    static func isUpcoming(_ row: TrainerDayRow, today: Day) -> Bool {
        row.run == nil && row.hosted == nil && row.workout.kind != .off && row.workout.kind != .race && row.workout.day >= today
    }

    static func pendingWeek(_ groups: [TrainerWeekGroup], day: Day, today: Day) -> [TrainerWorkout] {
        groups.first { $0.start == day.weekStart }?.rows.filter { isUpcoming($0, today: today) }.map(\.workout) ?? []
    }

    static func load(
        _ request: TrainerDayBriefingRequest, suggestion: CourseSuggestion?, time: RunTimeRange?, zones: PlanZones, context: ModelContext, today: Day
    ) async -> TrainerDayBriefing {
        let workout = request.workout
        let input = input(request, suggestion: suggestion, time: time, zones: zones, context: context, today: today)
        let briefing = PlannedBriefingBuilder.briefing(input)
        let chat = PlannedChatContextBuilder.context(
            title: workout.title, dateText: TrainerText.longDate(workout.day), input: input, briefing: briefing, goals: input.goals
        )
        let sentId = TrainerSendStore().records()[TrainerSendConstants.runKeyPrefix + workout.day.iso].flatMap { $0.kind == .run ? $0.workoutId : nil }
        let counts = await WorkoutChatStore.planned.questionCounts()
        return TrainerDayBriefing(day: workout.day, briefing: briefing, chat: chat, chatId: chatId(day: workout.day, sentId: sentId, counts: counts))
    }

    static func input(
        _ request: TrainerDayBriefingRequest, suggestion: CourseSuggestion?, time: RunTimeRange?, zones: PlanZones, context: ModelContext, today: Day
    ) -> BriefingInput {
        let workout = request.workout
        var input = PlannedBriefingLoader.input(
            plan: TrainerPlannedWorkoutBuilder.plan(workout, estimate: time), week: request.week.map { TrainerPlannedWorkoutBuilder.plan($0, estimate: nil) },
            context: context, today: today, weeklyGoalKm: request.weeklyGoalKm, course: request.course.map(course) ?? suggestion, easyBand: request.easyBand
        )
        input.zones = zones
        input.completed = nil
        if workout.day != today { input.readiness = nil }
        input.loop = BriefingLoopDay(isLong: workout.kind == .long, canChange: request.canChange, time: time)
        return input
    }

    static func chatId(day: Day, sentId: Int64?, counts: [Int64: Int]) -> Int64 {
        let own = Int64(day.year * 10_000 + day.month * 100 + day.day)
        guard counts[own, default: 0] == 0, let sentId, counts[sentId, default: 0] > 0 else { return own }
        return sentId
    }

    private static func course(_ resolved: ResolvedCourse) -> CourseSuggestion {
        CourseSuggestion(
            name: resolved.course.name, lapKilometers: resolved.course.meters / WorkoutConstants.metersPerKilometer, plan: .route(CourseRouteText.fact(resolved)),
            elevationGain: CourseResolver.knownGain(resolved.course) == nil ? nil : resolved.course.gain, profile: []
        )
    }
}
