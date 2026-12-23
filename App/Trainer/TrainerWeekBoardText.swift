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
        var text = Text(name).foregroundStyle(row.hosted == nil ? BrandColors.text : BrandColors.dim)
        let strength = row.strength.map(\.name)
        if !strength.isEmpty {
            text = text + Text(C.strengthJoiner + strength.joined(separator: C.strengthJoiner)).font(.caption).foregroundStyle(BrandColors.strength)
        }
        return text
    }

    static func lane(_ row: TrainerDayRow, runs: [WorkoutRowData], today: Day, difficulty: TrainerWeekDifficulty?) -> TrainerWeekLaneData {
        let isRun = row.workout.kind != .off && row.hosted == nil
        let status = status(row, today: today)
        let showsDistance = isRun && status?.hidesDistance != true
        let day = difficulty?.days.first { $0.day == row.workout.day }
        return TrainerWeekLaneData(
            day: row.workout.day,
            isToday: row.workout.day == today,
            title: title(row),
            load: isRun ? day.flatMap { load($0, isPending: showsDistance) } : nil,
            zone: isRun ? TrainerZones.mainZone(of: row.workout) : nil,
            meters: showsDistance ? meters(row, runs: runs) : nil,
            time: showsDistance ? time(row, runs: runs) : nil,
            status: status
        )
    }

    private static func load(_ day: TrainerWeekDifficultyDay, isPending: Bool) -> TrainerWeekLaneLoad? {
        if day.state == .done {
            guard day.plannedScore != nil || day.doneScore != nil else { return nil }
            return .done(planned: day.plannedScore, done: day.doneScore)
        }
        return isPending ? day.plannedScore.map(TrainerWeekLaneLoad.planned) : nil
    }

    static func hidingLinesAroundToday(_ lanes: [TrainerWeekLaneData]) -> [TrainerWeekLaneData] {
        lanes.indices.map { index in
            var lane = lanes[index]
            lane.hidesTopLine = index > 0 && lanes[index - 1].isToday
            return lane
        }
    }

    static func extraLane(_ run: WorkoutRowData, today: Day) -> TrainerWeekLaneData {
        TrainerWeekLaneData(
            day: Day(iso: run.dayIso) ?? run.weekStart,
            isToday: !run.isStrength && run.dayIso == today.iso,
            title: Text(run.title).foregroundStyle(BrandColors.text),
            meters: run.kilometers.map { $0 * TrainerConstants.metersPerKilometer },
            time: run.movingSeconds.map(RunTimeText.total),
            status: TrainerBoardStatus(text: doneMark, tone: .done, isSymbol: true)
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

    static func loadCaption(_ load: TrainerWeekLaneLoad, zone: Int?) -> Text {
        let prefix = Text(zone.map { ZoneText.short($0) + C.captionSeparator } ?? "").foregroundStyle(BrandColors.dim)
        switch load {
        case .planned(let score): return prefix + scaledLoad(score, label: C.loadLabel)
        case .done(let planned, let done?):
            let caption = prefix + scaledLoad(done, label: C.doneLoadLabel)
            guard let planned else { return caption }
            return caption + Text(C.captionSeparator + C.plannedLoadLabel + "\(planned)" + C.loadScale).foregroundStyle(BrandColors.dim)
        case .done(let planned, nil): return planned.map { prefix + scaledLoad($0, label: C.plannedLoadLabel) } ?? prefix
        }
    }

    private static func scaledLoad(_ score: Int, label: String) -> Text {
        Text(label).foregroundStyle(BrandColors.dim)
            + Text("\(score)" + C.loadScale).fontWeight(.semibold).foregroundStyle(BrandColors.text)
    }

    static func status(_ row: TrainerDayRow, today: Day) -> TrainerBoardStatus? {
        if row.hosted != nil { return TrainerBoardStatus(text: TrainerText.swappedStatus, tone: .dim, isSymbol: false, hidesDistance: true) }
        if row.workout.kind == .off {
            return row.workout.day == today ? TrainerBoardStatus(text: TrainerText.todayStatus, tone: .good, isSymbol: false) : nil
        }
        let other = row.run.flatMap { $0.day != row.workout.day ? C.space + TrainerText.weekdayShort($0.day) : nil } ?? ""
        switch row.status {
        case .done: return TrainerBoardStatus(text: doneMark + other, tone: .done, isSymbol: true)
        case .partial: return TrainerBoardStatus(text: C.attention + TrainerText.distance(row.run?.meters ?? 0), tone: .attention, isSymbol: false, hidesDistance: true)
        case .offTarget: return TrainerBoardStatus(text: C.attention + TrainerText.offTargetStatus, tone: .attention, isSymbol: false)
        case .missed: return TrainerBoardStatus(text: C.attention + TrainerText.missedStatus, tone: .attention, isSymbol: false, hidesDistance: true)
        case .skipped: return TrainerBoardStatus(text: TrainerText.skippedStatus, tone: .dim, isSymbol: false, hidesDistance: true)
        case .today: return TrainerBoardStatus(text: TrainerText.todayStatus, tone: .good, isSymbol: false)
        case .planned: return nil
        }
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

    static func moved(_ move: TrainerWorkoutMove) -> String {
        String(format: C.movedFormat, TrainerText.kindName(move.kind), TrainerText.weekdayShort(move.from), TrainerText.weekdayShort(move.to))
    }
}
