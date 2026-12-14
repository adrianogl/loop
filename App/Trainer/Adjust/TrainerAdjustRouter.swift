import Foundation
import Insights
import TrainingCore

enum TrainerAdjustRouter {
    private typealias C = TrainerAdjustConstants

    static func flow(for chip: TrainerAdjustChip, selectedDay: Day?, focusDay: Day?, today: Day) -> TrainerAdjustFlow {
        switch chip {
        case .swapDay, .littleTime: selectedDay.map(TrainerAdjustFlow.editDay) ?? .noDay
        case .lighterWeek: .lightWeek((focusDay ?? today).isoWeekStart)
        case .postponeLong: .postponeLong((focusDay ?? today).isoWeekStart)
        case .postponeWorkout: .moveWorkout(focusDay)
        case .reorderWeek: .reorderWeek
        case .pain: .request(.pain)
        case .paces, .goal: .planForm
        case .ask: .chat
        }
    }

    static func dayCells(workouts: [TrainerWorkout], adjustable: [Day], done: Set<Day>, today: Day) -> [TrainerAdjustDayCell] {
        let start = today.isoWeekStart
        let last = max(adjustable.last ?? today, start.adding(days: C.daysPerWeek - 1))
        return (0...start.days(until: last)).map { offset in
            let day = start.adding(days: offset)
            let workout = workouts.first { $0.day == day }
            let isDone = done.contains(day)
            return TrainerAdjustDayCell(
                day: day,
                weekday: TrainerAdjustText.stripWeekday(day, today: today),
                title: workout.map(TrainerText.dayName) ?? TrainerText.restTitle,
                detail: TrainerAdjustText.stripDetail(workout, done: isDone),
                isSelectable: adjustable.contains(day),
                isToday: day == today,
                isDone: isDone
            )
        }
    }

    static func preselectedDay(requested: Day?, adjustable: [Day], today: Day) -> Day? {
        guard let requested else { return adjustable.first { $0 >= today } }
        return adjustable.contains(requested) ? requested : nil
    }

    static func submit(text: String, chip: TrainerAdjustChip?, plan: TrainerPlan, today: Day) -> TrainerAdjustSubmit {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if chip == .ask { return .chat(body) }
        if chip != .pain, case .swap(let swap)? = TrainerChatActions.detect(question: body, answer: "", plan: plan, today: today).first {
            return .swap(swap)
        }
        let category = category(text: body, chip: chip)
        if category == .other, body.last == C.questionMark { return .chat(body) }
        return .request(category)
    }

    static func category(text: String, chip: TrainerAdjustChip?) -> TrainerRequestCategory {
        let classified = TrainerEngine.classify(requestText: text)
        let hint = chip.flatMap { C.categoryHints[$0] }
        if let chip, C.excludedCategories[chip]?.contains(classified) == true { return hint ?? .other }
        if chip == .pain { return .pain }
        return classified == .other ? hint ?? .other : classified
    }

    static func request(category: TrainerRequestCategory, text: String, from: Day, until: Day?) -> TrainerRequest {
        TrainerRequest(category: category, text: text.trimmingCharacters(in: .whitespacesAndNewlines), from: from, until: until.map { max($0, from) })
    }

    static func requestFrom(selectedDay: Day?, today: Day) -> Day {
        max(selectedDay ?? today, today)
    }

    static func proposal(
        action: TrainerAdjustAction, before: TrainerPlan, after: TrainerPlan, today: Day, fallback: String, warning: TrainerSwapWarning? = nil,
        rowsFrom: Day? = nil, choosesDays: Bool = false
    ) -> TrainerAdjustProposal {
        let all = rows(before: before.workouts, after: after.workouts, from: min(rowsFrom ?? today, today))
        let created = after.versions.count > before.versions.count ? after.versions.last : nil
        let limit = choosesDays ? all.count : C.rowLimit
        let summary = all.isEmpty ? TrainerAdjustText.noChange : created?.summary ?? fallback
        return TrainerAdjustProposal(
            action: action,
            summary: choosesDays && !all.isEmpty ? "\(summary) \(TrainerAdjustText.chooseDays)" : summary,
            scope: scope(all, today: today),
            rows: all.prefix(limit).map { row in
                guard choosesDays else { return row }
                var row = row
                row.reason = created?.changes.first { $0.day == row.day }?.reason
                return row
            },
            hiddenRows: max(0, all.count - limit),
            warning: warning,
            choosesDays: choosesDays
        )
    }

    static func postponeNote(_ postpone: TrainerLongPostpone, nextIndex: Int?, published: Day?) -> String? {
        let next = postpone.from.isoWeekStart.adding(days: C.daysPerWeek)
        if let published, published >= next { return nil }
        return TrainerAdjustText.postponePublishNote(postpone, nextIndex: nextIndex)
    }

    static func rows(before: [TrainerWorkout], after: [TrainerWorkout], from: Day) -> [TrainerAdjustRow] {
        let days = Set((before + after).map(\.day)).filter { $0 >= from }.sorted()
        return days.compactMap { day in
            let old = cell(before.first { $0.day == day })
            let new = cell(after.first { $0.day == day })
            guard old != new else { return nil }
            return TrainerAdjustRow(day: day, label: TrainerAdjustText.rowLabel(day), before: old, after: new)
        }
    }

    static func scope(_ rows: [TrainerAdjustRow], today: Day) -> String? {
        guard let last = rows.last?.day else { return nil }
        if last.weekStart == today.weekStart { return TrainerAdjustText.thisWeek }
        return TrainerAdjustText.until(last)
    }

    private static func cell(_ workout: TrainerWorkout?) -> TrainerAdjustCell {
        guard let workout else { return TrainerAdjustCell(title: TrainerText.restTitle, detail: "") }
        let line = TrainerText.dayLine(workout)
        return TrainerAdjustCell(title: line.title, detail: line.detail)
    }
}
