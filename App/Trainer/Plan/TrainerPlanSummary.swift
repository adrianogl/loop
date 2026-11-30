import Foundation
import Insights
import TrainingCore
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
        let days = (1...C.weekdayCount)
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
        Set(sessions.map(\.weekday)).sorted().map { TrainerText.weekdayName($0 - 1) }.joined(separator: ", ")
    }

    static func lastSendDay(planLast: Day, mfitEnd: Day?) -> Day {
        mfitEnd.map { max($0, planLast) } ?? planLast
    }

    static func watch(
        records: [String: TrainerSentRecord], updatedAt: Date?, first: Day, last: Day, isApple: Bool, runFromTrainer: Bool,
        sending: Bool, now: Date, calendar: Calendar = .current
    ) -> TrainerPlanWatchSummary {
        let count = records.values.filter { record in
            Day(iso: record.day).map { $0 >= first && $0 <= last } ?? false
        }.count
        var support = [T.period(first: first, last: last)]
        if sending {
            support.append(T.sending)
        } else if let updatedAt {
            support.append(T.updated(updatedAt, now: now, calendar: calendar))
        }
        let note = isApple ? T.appleNote : runFromTrainer ? T.onlyApp : "\(T.advisoryNote) \(T.onlyApp)"
        return TrainerPlanWatchSummary(
            device: isApple ? T.appleWatch : T.garmin, title: T.watchTitle(count),
            support: support.joined(separator: " · "), note: note
        )
    }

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
            changes: count > 0 ? T.changesThisWeek(count) : nil, hasCycleAnalysis: hasCycleAnalysis, previousCycles: previousCycles
        )
    }
}
