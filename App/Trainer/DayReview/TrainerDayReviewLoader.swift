import Foundation
import Insights
import LoopCore
import Storage
import SwiftData

@MainActor
enum TrainerDayReviewLoader {
    static func isReviewable(_ row: TrainerDayRow) -> Bool {
        row.run != nil && row.hosted == nil && row.workout.kind != .off && row.workout.kind != .race
    }

    static func load(_ request: TrainerDayReviewRequest, time: RunTimeRange?, zones: PlanZones, context: ModelContext, today: Day) -> TrainerDayReview {
        var workout = request.workout
        workout.day = request.run.day
        let input = TrainerDayBriefingLoader.input(
            TrainerDayBriefingRequest(
                workout: workout, course: nil, canChange: false, week: [], easyBand: request.easyBand, weeklyGoalKm: 0, dataToken: request.dataToken
            ),
            suggestion: nil, time: time, zones: zones, context: context, today: today
        )
        let forecast = PlannedForecastBuilder.forecast(input.plan, similar: input.similar, goals: input.goals, time: time)
        return TrainerDayReview(
            day: request.workout.day,
            table: TrainerDayReviewBuilder.table(request.workout, run: request.run, forecast: forecast, timerSeconds: timerSeconds(request.run, context: context)),
            briefing: PlannedBriefingBuilder.briefing(input)
        )
    }

    private static func timerSeconds(_ run: TrainerRun, context: ModelContext) -> Double? {
        let id = run.activityId
        var descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.activityId == id })
        descriptor.fetchLimit = 1
        guard let record = (try? context.fetch(descriptor))?.first, let meters = record.distance,
              abs(meters - run.meters) <= TrainerDayReviewConstants.sameRecordMeters else { return nil }
        return record.duration
    }
}
