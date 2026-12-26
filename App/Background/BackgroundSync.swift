import BackgroundTasks
import Foundation

enum BackgroundSync {
    private typealias C = BackgroundConstants

    static func register(model: @escaping @MainActor () -> AppModel?) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: C.refreshTaskId, using: .main) { task in
            nonisolated(unsafe) let task = task
            MainActor.assumeIsolated {
                guard let current = model() else {
                    task.setTaskCompleted(success: false)
                    return
                }
                handle(task, model: current)
            }
        }
    }

    static func schedule(now: Date = .now, calendar: Calendar = .current, readinessComplete: Bool) {
        let request = BGAppRefreshTaskRequest(identifier: C.refreshTaskId)
        let begin = nextBeginDate(after: now, calendar: calendar, readinessComplete: readinessComplete)
        let awaitsNotice = WorkoutNoticeSelection.awaitsNotice(defaults: AccountScope.current.defaults, now: now)
        request.earliestBeginDate = earliestBegin(regular: begin, now: now, awaitsNotice: awaitsNotice)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func scheduleWorkoutRetry(at date: Date = .now.addingTimeInterval(WorkoutNoticeConstants.retryDelay)) {
        let request = BGAppRefreshTaskRequest(identifier: C.refreshTaskId)
        request.earliestBeginDate = date
        try? BGTaskScheduler.shared.submit(request)
    }

    static func earliestBegin(regular: Date, now: Date, awaitsNotice: Bool) -> Date {
        guard awaitsNotice else { return regular }
        return min(regular, now.addingTimeInterval(WorkoutNoticeConstants.retryDelay))
    }

    static func nextBeginDate(after now: Date, calendar: Calendar, readinessComplete: Bool) -> Date {
        let today = calendar.startOfDay(for: now)
        let refreshToday = calendar.date(bySettingHour: C.refreshHour, minute: 0, second: 0, of: today) ?? now
        if now < refreshToday { return refreshToday }
        let retry = now.addingTimeInterval(C.retryInterval)
        let ceiling = calendar.date(bySettingHour: C.retryCeilingHour, minute: 0, second: 0, of: today) ?? now
        if !readinessComplete, retry < ceiling { return retry }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        return calendar.date(bySettingHour: C.refreshHour, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    @MainActor private static func handle(_ task: BGTask, model: AppModel) {
        schedule(readinessComplete: false)
        nonisolated(unsafe) let task = task
        model.backgroundDeadline = .now.addingTimeInterval(WeeklyPublishConstants.backgroundRefreshBudget)
        let work = Task {
            await model.quickMorningNotice()
            await WorkoutFinishNotifier.shared.refresh(model: model)
            await model.refreshInstallState()
            let succeeded = await model.syncNow(.background)
            await model.trainer.settleAutoAdjust()
            await model.backgroundSend()
            await model.finishWeeklyEmail()
            model.backgroundDeadline = nil
            schedule(readinessComplete: model.todayReadinessComplete)
            task.setTaskCompleted(success: succeeded && !Task.isCancelled)
        }
        task.expirationHandler = { @Sendable in
            Task { @MainActor in
                work.cancel()
                model.cancelSync()
                model.weeklyEmailTask?.cancel()
                model.trainer.cancelAutoAdjust()
            }
        }
    }
}
