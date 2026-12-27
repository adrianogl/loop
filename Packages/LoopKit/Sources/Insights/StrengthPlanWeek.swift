import Foundation
import LoopCore

extension StrengthPlan {
    public func weekEntries(_ day: Day) -> [StrengthWeekEntry] {
        let start = day.isoWeekStart
        let moves = weekMoves ?? []
        return sessions.filter { $0.source == .trainer }.map { session in
            let origin = start.adding(days: session.weekday - 1)
            let move = moves.last { $0.sessionId == session.id && $0.from == origin }
            return StrengthWeekEntry(session: session, origin: origin, day: move.map(\.to) ?? origin)
        }
    }

    public func sessions(on day: Day) -> [TrainerStrengthSession] {
        guard isActive(on: day) else { return [] }
        return weekEntries(day).filter { $0.day == day }.map { entry in
            var session = entry.session
            session.weekday = day.isoWeekday
            return session
        }
    }

    public func countedSessions(on day: Day, raceDay: Day? = nil) -> [TrainerStrengthSession] {
        isRaceRest(day, raceDay: raceDay) ? [] : sessions(on: day)
    }

    public func sessions(weekStarting start: Day, raceDay: Day? = nil) -> [TrainerStrengthSession] {
        (0..<StrengthPlanConstants.daysPerWeek).flatMap { countedSessions(on: start.adding(days: $0), raceDay: raceDay) }
    }

    public var ownRaceDay: Day? {
        guard case .untilRace(_, let day) = validity else { return nil }
        return day
    }

    private func isRaceRest(_ day: Day, raceDay: Day?) -> Bool {
        [raceDay, ownRaceDay].compactMap { $0 }.contains { (0...StrengthGeneratorConstants.raceRestDays).contains(day.days(until: $0)) }
    }

    public func replacingWeekMoves(_ week: Day, with entries: [StrengthWeekEntry]) -> StrengthPlan {
        var result = self
        let start = week.isoWeekStart
        let kept = (weekMoves ?? []).filter { $0.from.isoWeekStart != start }
        let overrides = Dictionary(entries.map { ($0.session.id, $0) }, uniquingKeysWith: { _, last in last })
        let full = weekEntries(start).map { overrides[$0.session.id] ?? $0 }
        let added = full.filter { $0.day != $0.origin }.map { StrengthWeekMove(sessionId: $0.session.id, from: $0.origin, to: $0.day) }
        let moves = kept + added
        result.weekMoves = moves.isEmpty ? nil : moves
        return result
    }
}
