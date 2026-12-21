import Insights
import SwiftUI
import LoopCore
import WorkoutAnalysis

enum TrainerWeekBoardText {
    private typealias C = TrainerWeekBoardConstants

    static let doneMark = "✓"

    static func title(_ row: TrainerDayRow) -> Text {
        let workout = row.workout
        var name = workout.kind == .off ? TrainerText.restTitle : TrainerText.dayName(workout)
        if workout.kind == .long { name += C.space + TrainerText.distance(workout.totalMeters) }
        var text = Text(name).foregroundStyle(row.hosted == nil ? BrandColors.text : BrandColors.dim)
        let strength = row.strength.map(\.name)
        if !strength.isEmpty {
            text = text + Text(C.strengthJoiner + strength.joined(separator: C.strengthJoiner)).font(.caption).foregroundStyle(BrandColors.dim)
        }
        if row.isChanged {
            text = text + Text(C.separator + TrainerText.changedStatus).font(.caption).foregroundStyle(BrandColors.dim)
        }
        return text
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
        case .skipped: return TrainerBoardStatus(text: C.neutral + TrainerText.skippedStatus, tone: .dim, isSymbol: false, hidesDistance: true)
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

    static func fallbackIntensity(_ kind: TrainerDayKind) -> TrainerIntensity? {
        switch kind {
        case .threshold, .vo2max, .race: .hard
        case .long: .moderate
        case .easy, .optionalEasy: .light
        case .off: nil
        }
    }

    static func load(_ week: TrainerWeekDifficulty) -> String {
        guard let planned = week.plannedScore else { return String(format: C.loadFormat, week.score) }
        return String(format: C.loadPlannedFormat, week.score, planned)
    }

    static func volume(doneKilometers: Double, planned: Double?) -> String? {
        let done = WorkoutFormat.kilometers(doneKilometers * TrainerConstants.metersPerKilometer)
        guard let planned, planned > 0 else { return doneKilometers > 0 ? done + C.kilometerSuffix : nil }
        return String(format: C.volumeFormat, done, WorkoutFormat.kilometers(planned * TrainerConstants.metersPerKilometer))
    }

    static func moved(_ move: TrainerWorkoutMove) -> String {
        String(format: C.movedFormat, TrainerText.kindName(move.kind), TrainerText.weekdayShort(move.from), TrainerText.weekdayShort(move.to))
    }
}
