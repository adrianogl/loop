import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerUpNextText {
    private typealias C = TrainerUpNextConstants

    static func when(_ day: Day, today: Day) -> String {
        let date = "\(TrainerText.weekdayShort(day)) \(day.day)/\(day.month)"
        if day == today { return C.today + C.separator + date }
        if day == today.adding(days: 1) { return C.tomorrow + C.separator + date }
        return date
    }

    static func pill(_ day: Day, today: Day) -> String {
        C.nextPill + C.separator + relativeDay(day, today: today)
    }

    static func relativeDay(_ day: Day, today: Day) -> String {
        if day == today { return C.today }
        if day == today.adding(days: 1) { return C.tomorrow }
        return "\(TrainerText.weekdayShort(day)) \(day.day)/\(day.month)"
    }

    static func accessoryExpanded(_ line: TrainerDayLine, day: Day, today: Day) -> String {
        let when = relativeDay(day, today: today)
        return when.prefix(1).uppercased() + when.dropFirst() + C.separator + line.title
    }

    static func accessoryInline(_ workout: TrainerWorkout, today: Day) -> String {
        "\(TrainerText.dayName(workout)) \(TrainerText.distance(workout.totalMeters))" + C.separator + relativeDay(workout.day, today: today)
    }

    static func caption(_ detail: String, following: TrainerDayRow?) -> String {
        let next = following.map { row in
            C.followingPrefix.lowercased() + TrainerText.weekdayShort(row.workout.day) + C.followingJoiner + TrainerText.dayLine(row.workout).title
        }
        return [detail, next].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: C.separator)
    }

    static func following(_ row: TrainerDayRow) -> String {
        let day = row.workout.day
        return C.followingPrefix + "\(TrainerText.weekdayShort(day)) \(day.day)/\(day.month)" + C.separator + TrainerText.dayLine(row.workout).title
    }

    static func scoreboardLine(_ board: TrainerScoreboard) -> String? {
        var parts = [TrainerText.scoreboardQuality(board)]
        if let seconds = board.predictionDeltaSeconds, let meters = board.predictionMeters,
           let change = EvolutionText.changePhrase(seconds, .duration, feminine: true), change != EvolutionConstants.noChange {
            let label = meters >= 10_000 ? "\(Int((meters / TrainerConstants.metersPerKilometer).rounded())) km" : TrainerText.distance(meters)
            parts.append(String(format: C.predictionFormat, label, change))
        }
        let line = parts.compactMap { $0 }.joined(separator: C.separator)
        return line.isEmpty ? nil : line
    }

    static func headline(_ line: TrainerDayLine, showsDetail: Bool) -> TrainerUpNextHeadline {
        let parts = line.title.components(separatedBy: C.separator)
        let title = parts.prefix(C.headlineParts).joined(separator: C.separator)
        let extra = Array(parts.dropFirst(C.headlineParts)) + (showsDetail && !line.detail.isEmpty ? [line.detail] : []) + line.tags.map(\.text)
        return TrainerUpNextHeadline(title: title, caption: extra.joined(separator: C.separator))
    }

    static func stepParts(_ step: TrainerStepRow) -> (label: String, value: String) {
        let parts = step.title.components(separatedBy: C.separator)
        let label = parts.first ?? step.title
        let time = step.time != nil ? step.subtitle : nil
        let value = (Array(parts.dropFirst()) + [time].compactMap { $0 }).joined(separator: C.separator)
        return (label, value)
    }
}
