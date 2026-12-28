import Insights
import SwiftUI
import LoopCore
import WorkoutAnalysis

enum TrainerWeekBoardText {
    private typealias C = TrainerWeekBoardConstants

    static let doneMark = "✓"

    static func title(_ row: TrainerDayRow) -> Text {
        let workout = row.workout
        let name = workout.kind == .off ? TrainerText.restTitle : TrainerText.dayName(workout)
        let isDim = row.hosted != nil || row.workout.kind == .off || row.status == .missed || row.status == .skipped
        return Text(name).foregroundStyle(isDim ? BrandColors.dim : BrandColors.text)
    }

    static func lane(_ row: TrainerDayRow, runs: [WorkoutRowData], today: Day, difficulty: TrainerWeekDifficulty?) -> TrainerWeekLaneData {
        let isRun = row.workout.kind != .off && row.hosted == nil
        let isPending = row.status == .missed || row.status == .skipped
        let day = difficulty?.days.first { $0.day == row.workout.day }
        return TrainerWeekLaneData(
            day: row.workout.day,
            isToday: row.workout.day == today,
            isRest: row.workout.kind == .off && row.hosted == nil,
            title: title(row),
            load: isRun ? day.flatMap { load($0, isPending: isPending) } : nil,
            zone: isRun ? TrainerZones.mainZone(of: row.workout) : nil,
            intensity: isRun ? day?.intensity ?? day?.plannedIntensity : nil,
            meters: isRun ? meters(row, runs: runs) : nil,
            isDistancePending: isPending,
            detail: detail(row, runs: runs),
            mark: mark(row)
        )
    }

    private static func load(_ day: TrainerWeekDifficultyDay, isPending: Bool) -> TrainerWeekLaneLoad? {
        if day.state == .done {
            guard day.plannedScore != nil || day.doneScore != nil else { return nil }
            return .done(planned: day.plannedScore, done: day.doneScore)
        }
        return day.plannedScore.map { isPending ? .missed($0) : .planned($0) }
    }

    static func detail(_ row: TrainerDayRow, runs: [WorkoutRowData]) -> TrainerWeekLaneDetail? {
        if row.hosted != nil { return TrainerWeekLaneDetail(text: TrainerText.swappedStatus) }
        guard row.workout.kind != .off else { return nil }
        if let score = runs.compactMap(\.score).first { return scoreDetail(score) }
        return switch row.status {
        case .missed: TrainerWeekLaneDetail(text: TrainerText.missedStatus)
        case .skipped: TrainerWeekLaneDetail(text: TrainerText.skippedStatus)
        case .partial: TrainerWeekLaneDetail(
            text: String(format: C.plannedDistanceFormat, TrainerText.distance(row.workout.totalMeters)), tone: .attention
        )
        case .offTarget: TrainerWeekLaneDetail(text: TrainerText.offTargetStatus, tone: .attention)
        case .done, .today, .planned: time(row, runs: runs).map { TrainerWeekLaneDetail(text: $0) }
        }
    }

    private static func scoreDetail(_ score: Int) -> TrainerWeekLaneDetail {
        TrainerWeekLaneDetail(text: String(format: C.scoreFormat, score))
    }

    static func mark(_ row: TrainerDayRow) -> String? {
        guard row.hosted == nil, row.workout.kind != .off else { return nil }
        guard let run = row.run else { return row.status == .done ? doneMark : nil }
        return run.day == row.workout.day ? doneMark : doneMark + C.space + TrainerText.weekdayShort(run.day)
    }

    static func strengthLane(_ strength: TrainerWeekStrength, today: Day, preview: TrainerWeekStrengthPreview?) -> TrainerWeekStrengthLaneData {
        let seconds = strength.isDone ? strength.activity?.movingSeconds : preview?.minutes.map { Double($0) * RunTimeConstants.secondsPerMinute }
        return TrainerWeekStrengthLaneData(
            day: strength.showsDate ? Day(iso: strength.dayIso) : nil, isToday: strength.dayIso == today.iso, hidesTopLine: !strength.showsDate,
            name: preview?.adjustedName ?? strength.name, time: seconds.flatMap { $0 > 0 ? RunTimeText.total($0) : nil },
            heartRate: strength.activity?.averageHeartRate.flatMap { $0 > 0 ? String(format: C.heartRateFormat, Int($0.rounded())) : nil },
            sets: preview?.sets, isDone: strength.isDone
        )
    }

    static func strengthLabel(_ data: TrainerWeekStrengthLaneData) -> String {
        [C.strengthLabel, data.name, data.time, data.sets.map(TrainerWeekStrengthText.label), data.heartRate, data.isDone ? C.doneLabel : nil].compactMap { $0 }.joined(separator: C.labelSeparator)
    }

    static func extraLane(_ run: WorkoutRowData, today: Day) -> TrainerWeekLaneData {
        TrainerWeekLaneData(
            day: Day(iso: run.dayIso) ?? run.weekStart,
            isToday: !run.isStrength && run.dayIso == today.iso,
            title: Text(run.title).foregroundStyle(BrandColors.text),
            meters: run.kilometers.map { $0 * TrainerConstants.metersPerKilometer },
            detail: run.score.map(scoreDetail) ?? run.movingSeconds.map { TrainerWeekLaneDetail(text: RunTimeText.total($0)) },
            mark: doneMark
        )
    }

    private static func meters(_ row: TrainerDayRow, runs: [WorkoutRowData]) -> Double {
        guard !runs.isEmpty else { return row.run?.meters ?? row.workout.totalMeters }
        return runs.compactMap(\.kilometers).reduce(0, +) * TrainerConstants.metersPerKilometer
    }

    static func time(_ row: TrainerDayRow, runs: [WorkoutRowData]) -> String? {
        let seconds = runs.isEmpty ? row.run?.seconds ?? 0 : runs.compactMap(\.movingSeconds).reduce(0, +)
        return seconds > 0 ? RunTimeText.total(seconds) : row.estimate.map(RunTimeText.range)
    }

    static func loadCaption(_ load: TrainerWeekLaneLoad, zone: Int?, intensity: TrainerIntensity? = nil) -> Text {
        let prefix = intensityPrefix(intensity) + Text(zone.map { ZoneText.short($0) + C.captionSeparator } ?? "").foregroundStyle(BrandColors.dim)
        switch load {
        case .planned(let score): return prefix + scaledLoad(score, label: C.loadLabel)
        case .missed(let score): return prefix + Text(C.plannedLoadLabel + "\(score)" + C.loadScale).foregroundStyle(BrandColors.dim)
        case .done(let planned, let done?):
            let caption = prefix + scaledLoad(done, label: C.doneLoadLabel)
            guard let planned else { return caption }
            return caption + Text(C.captionSeparator + C.plannedLoadLabel + "\(planned)" + C.loadScale).foregroundStyle(BrandColors.dim)
        case .done(let planned, nil): return planned.map { prefix + scaledLoad($0, label: C.plannedLoadLabel) } ?? prefix
        }
    }

    private static func intensityPrefix(_ intensity: TrainerIntensity?) -> Text {
        guard let intensity else { return Text("") }
        return Text(TrainerDifficultyText.intensityName(intensity).capitalized).foregroundStyle(BrandColors.text)
            + Text(C.captionSeparator).foregroundStyle(BrandColors.dim)
    }

    private static func scaledLoad(_ score: Int, label: String) -> Text {
        Text(label).foregroundStyle(BrandColors.dim)
            + Text("\(score)" + C.loadScale).fontWeight(.semibold).foregroundStyle(BrandColors.text)
    }

    static func color(_ tone: TrainerBoardTone) -> Color {
        switch tone {
        case .done: BrandColors.text
        case .good: BrandColors.accent
        case .attention: BrandColors.attentionText
        case .dim: BrandColors.dim
        }
    }

    static func loadColor(zone: Int?) -> Color {
        zone == nil ? BrandColors.text : BrandColors.zone(zone)
    }

    static func moved(_ move: TrainerWorkoutMove, workout: TrainerWorkout) -> String {
        let format = workout.name.isPlural ? C.movedPluralFormat : C.movedFormat
        return String(format: format, workout.displayName, TrainerText.weekdayShort(move.from), TrainerText.weekdayShort(move.to))
    }
}
