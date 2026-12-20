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

    static func following(_ row: TrainerDayRow) -> String {
        let day = row.workout.day
        return C.followingPrefix + "\(TrainerText.weekdayShort(day)) \(day.day)/\(day.month)" + C.separator + TrainerText.dayLine(row.workout).title
    }

    static func doneSummary(_ items: [TrainerWeekItem]) -> String? {
        let days = Array(Set(items.map(\.dayIso))).sorted().compactMap(Day.init(iso:))
        guard let first = days.first, let last = days.last else { return nil }
        let names = days.count == 1 ? TrainerText.weekdayShort(first)
            : TrainerText.weekdayShort(first) + (days.count == 2 ? C.pairJoiner : C.rangeJoiner) + TrainerText.weekdayShort(last)
        let planned = items.filter { if case .planned(let row) = $0 { row.workout.kind != .off && row.run == nil } else { false } }.count
        let done = items.filter { item in
            switch item {
            case .plannedDone(let row, _): row.hosted == nil
            case .planned(let row): row.workout.kind != .off && row.run != nil
            case .done: false
            }
        }.count
        let meters = items.reduce(0.0) { total, item in
            switch item {
            case .plannedDone(_, let runs): total + runs.compactMap(\.kilometers).reduce(0, +) * TrainerConstants.metersPerKilometer
            case .done(let run) where !run.isStrength: total + (run.kilometers ?? 0) * TrainerConstants.metersPerKilometer
            default: total
            }
        }
        var parts = [names.prefix(1).uppercased() + names.dropFirst()]
        let total = planned + done
        if total > 0 && planned == 0 {
            parts[0] += " " + (done == 1 ? C.doneSingular : C.donePlural)
        } else if total > 0 {
            parts.append(String(format: C.partialFormat, done, total))
        }
        if meters > 0 { parts.append(TrainerText.distance(meters)) }
        return parts.joined(separator: C.separator)
    }

    static func goalLine(current: Double, needed: Double, behind: Bool) -> String {
        (behind ? C.attentionMark : C.onTrackMark) + String(format: C.goalLineFormat, WorkoutFormat.clock(current), WorkoutFormat.clock(needed))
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

    static func weekGroupTitle(_ title: String, count: Int) -> String {
        title + C.separator + "\(count)"
    }
}
