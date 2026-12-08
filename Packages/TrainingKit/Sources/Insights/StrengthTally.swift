import TrainingCore

public struct StrengthSourceTally: Sendable, Equatable {
    public let source: TrainerStrengthSource
    public let done: Int
    public let planned: Int

    public init(source: TrainerStrengthSource, done: Int, planned: Int) {
        self.source = source
        self.done = done
        self.planned = planned
    }
}

public enum StrengthTally {
    public static func week(start: Day, sessions: [TrainerStrengthSession], doneDays: Set<Day>) -> [StrengthSourceTally] {
        let week = Set((0..<TrainerEngineConstants.daysPerWeek).map { start.adding(days: $0) })
        var spare = doneDays.intersection(week)
        var exact: [TrainerStrengthSource: Int] = [:]
        for session in sessions where spare.contains(start.firstDay(onISOWeekday: session.weekday)) {
            spare.remove(start.firstDay(onISOWeekday: session.weekday))
            exact[session.source, default: 0] += 1
        }
        return TrainerStrengthSource.allCases.compactMap { source in
            let planned = sessions.filter { $0.source == source }.count
            guard planned > 0 else { return nil }
            let matched = exact[source] ?? 0
            let extra = min(planned - matched, spare.count)
            spare = Set(spare.sorted().dropFirst(extra))
            return StrengthSourceTally(source: source, done: matched + extra, planned: planned)
        }
    }
}
