import Foundation
import Insights
import LoopCore

enum WeekClosingBuilder {
    static func closing(
        _ input: WeeklyPublishInput, group: TrainerWeekGroup?, difficulty: TrainerWeekDifficulty?, longClosed: Bool?, isShareable: Bool, planStamp: Int?, at now: Date
    ) -> WeekClosing {
        WeekClosing(
            start: input.closedStart.iso, number: input.closedIndex, nextNumber: input.nextWeek?.index, updatedAt: now,
            payload: WeeklyEmailBuilder.payload(input), load: difficulty?.score, plannedLoad: difficulty?.plannedScore,
            days: input.report.days.map { day in
                let workout = group?.rows.first { $0.workout.day == day.day && $0.workout.kind != .off }?.workout
                let load = difficulty?.days.first { $0.day == day.day }
                return WeekClosingDay(
                    day: day.day.iso, zone: workout.flatMap(TrainerZones.mainZone), plannedLoad: load?.plannedScore, doneLoad: load?.doneScore,
                    plannedKm: day.plannedKm.map(WeeklyEmailBuilder.decimal), doneKm: day.doneKm.map(WeeklyEmailBuilder.decimal)
                )
            },
            longClosed: longClosed, isShareable: isShareable, planStamp: planStamp
        )
    }

    static func plannedStrength(_ closing: WeekClosing) -> [WeeklyStrengthPlanned]? {
        let days = closing.payload.closed.strengthDays
        guard !days.isEmpty else { return nil }
        return days.compactMap { item in
            guard let day = Day(iso: item.day), let source = TrainerStrengthSource.allCases.first(where: { TrainerStrengthText.sourceName($0) == item.source }) else { return nil }
            return WeeklyStrengthPlanned(day: day, source: source, title: item.title)
        }
    }
}

extension WeekClosing {
    func keepingDevice(of copy: WeekClosing?) -> WeekClosing {
        guard let copy, payload.watch == nil, let watch = copy.payload.watch else { return self }
        return replacing(WeeklyEmailPayload(
            version: payload.version, weekStart: payload.weekStart, publishedAt: payload.publishedAt, trigger: payload.trigger, closed: payload.closed,
            analysis: payload.analysis, next: payload.next, watch: watch
        ))
    }

    func hasSameContent(as other: WeekClosing) -> Bool {
        payload.closed == other.payload.closed && payload.analysis == other.payload.analysis && payload.next == other.payload.next
            && payload.watch == other.payload.watch && number == other.number && nextNumber == other.nextNumber && load == other.load
            && plannedLoad == other.plannedLoad && days == other.days && longClosed == other.longClosed && isShareable == other.isShareable && planStamp == other.planStamp
    }

    private func replacing(_ payload: WeeklyEmailPayload) -> WeekClosing {
        WeekClosing(
            start: start, number: number, nextNumber: nextNumber, updatedAt: updatedAt, payload: payload, load: load, plannedLoad: plannedLoad, days: days,
            longClosed: longClosed, isShareable: isShareable, planStamp: planStamp
        )
    }
}
