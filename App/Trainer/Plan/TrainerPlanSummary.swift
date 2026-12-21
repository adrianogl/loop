import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerPlanSummary {
    private typealias T = TrainerPlanScreenText
    private typealias C = TrainerPlanScreenConstants

    static func run(_ plan: TrainerPlan, weekIndex: Int?) -> TrainerPlanRunSummary {
        var support: [String] = []
        if let progress = TrainerText.weekProgress(index: weekIndex, total: plan.weeks.count) {
            support.append(progress.prefix(1).uppercased() + progress.dropFirst())
        }
        if let seconds = plan.target.goalSeconds {
            support.append(String(format: TrainerText.goalFormat, WorkoutFormat.clock(seconds)))
        }
        let days = WeekStart.current.isoWeekdays
            .filter { plan.structure[$0].map(C.runningKinds.contains) ?? false }
            .map { TrainerText.weekdayName($0 - 1) }
        var long = [TrainerText.longModeName(plan.longMode).lowercased()]
        if plan.outAndBack { long.append(T.outAndBack) }
        let light = plan.weeks
            .filter { plan.lightWeeks.contains($0.start) || plan.earlyLightWeeks[$0.start] != nil }
            .map { T.lightWeek($0.index) }
        return TrainerPlanRunSummary(
            title: TrainerText.targetTitle(plan.target),
            support: support.isEmpty ? nil : support.joined(separator: " · "),
            days: days.joined(separator: ", "),
            long: long.joined(separator: " · "),
            zones: T.threshold(plan.paces.threshold),
            lightWeeks: light.isEmpty ? T.noLightWeeks : light.joined(separator: ", ")
        )
    }

    static func strength(plan: StrengthPlan?, ended: Bool, sessions: [TrainerStrengthSession]) -> TrainerPlanStrengthSummary {
        let trainer = sessions.filter { $0.source == .trainer }
        let mfit = sessions.filter { $0.source == .mfit }
        return TrainerPlanStrengthSummary(
            validity: plan.map { ended ? T.ended($0.end) : T.until($0.end) },
            title: plan.map { StrengthPlanText.objectiveName($0.objective) } ?? T.noStrengthTitle,
            support: mfit.isEmpty ? nil : T.mfitParallel,
            trainer: trainerLine(trainer),
            mfit: mfit.isEmpty ? nil : "\(weekdays(mfit)) · \(T.readOnly)"
        )
    }

    static func trainerLine(_ sessions: [TrainerStrengthSession]) -> String? {
        guard let low = sessions.map(\.minutes).min(), let high = sessions.map(\.minutes).max() else { return nil }
        let places = TrainerStrengthConstants.placeOrder
            .filter { place in sessions.contains { $0.place == place } }
            .map { TrainerStrengthText.placeName($0).lowercased() }
        return ([weekdays(sessions), T.minutes(low, high)] + places).joined(separator: " · ")
    }

    private static func weekdays(_ sessions: [TrainerStrengthSession]) -> String {
        WeekStart.current.sorted(Set(sessions.map(\.weekday))).map { TrainerText.weekdayName($0 - 1) }.joined(separator: ", ")
    }

    static func watch(
        records: [String: TrainerSentRecord], weekStart: Day, weekIndex: Int?, isApple: Bool, sending: Bool,
        lastRun: WeeklyPublishLastRun? = nil, publishMinutes: Int = WeeklyPublishConstants.defaultPublishMinutes
    ) -> TrainerPlanWatchSummary {
        let sunday = weekStart.adding(days: TrainerSendConstants.weekLastOffset)
        let days = records.values.compactMap { Day(iso: $0.day) }.filter { $0 >= weekStart && $0 <= sunday }
        var support = [
            WeeklyPublishText.workouts(days.count),
            WeeklyPublishText.cardRange(weekStart, TrainerSendWindow.shownLast(weekStart: weekStart, days: days)),
        ]
        if sending { support.append(T.sending) }
        return TrainerPlanWatchSummary(
            device: isApple ? T.appleWatch : T.garmin, title: WeeklyPublishText.onWatchTitle(index: weekIndex, first: weekStart),
            support: support.joined(separator: " · "), nextPublish: WeeklyPublishText.nextPublish(
                WeeklyPublishRule.anchor(closed: weekStart, lastRun: lastRun ?? WeeklyPublishRule.lastRun(plan: nil, closed: weekStart)), minutes: publishMinutes
            ),
            note: isApple ? T.appleNote : WeeklyPublishText.weekNote()
        )
    }

    static func watchRows(_ summary: TrainerPlanWatchSummary) -> [TrainerWatchLaneRow] {
        [
            TrainerWatchLaneRow(title: T.onWatchRow, detail: summary.support, value: summary.title),
            TrainerWatchLaneRow(title: WeeklyPublishText.nextPublishTitle, value: summary.nextPublish),
        ]
    }

    static func showsSendToggles(isApple: Bool) -> Bool { !isApple }

    static func toggles(_ settings: TrainerSendSettings) -> TrainerWatchToggles {
        let kinds = settings.auto?.kinds ?? []
        return TrainerWatchToggles(run: settings.runFromTrainer && kinds.contains(.run), strength: kinds.contains(.strength))
    }

    static func settings(_ settings: TrainerSendSettings, run: Bool? = nil, strength: Bool? = nil) -> TrainerSendSettings {
        var updated = toggles(settings)
        if let run { updated.run = run }
        if let strength { updated.strength = strength }
        return self.settings(settings, applying: updated)
    }

    static func settings(_ settings: TrainerSendSettings, applying toggles: TrainerWatchToggles) -> TrainerSendSettings {
        var updated = settings
        updated.runFromTrainer = toggles.run == self.toggles(settings).run ? settings.runFromTrainer : toggles.run
        updated.auto = switch (toggles.run, toggles.strength) {
        case (true, true): .both
        case (true, false): .run
        case (false, true): .strength
        case (false, false): nil
        }
        return updated
    }

    static func history(versions: [TrainerVersion], weekStart: Day, hasCycleAnalysis: Bool, previousCycles: Int) -> TrainerPlanHistorySummary {
        let count = versions.filter { $0.number > 1 && Day.today(now: $0.createdAt) >= weekStart }.count
        return TrainerPlanHistorySummary(
            changes: count > 0 ? T.changesThisWeek(count) : nil, changeCount: count, hasCycleAnalysis: hasCycleAnalysis, previousCycles: previousCycles
        )
    }
}
