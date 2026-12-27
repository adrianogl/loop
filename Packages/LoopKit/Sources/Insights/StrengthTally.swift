import LoopCore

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
    public static func week(
        start: Day, sessions: [TrainerStrengthSession], done: [Day: Int], isPlanActive: (Day) -> Bool = { _ in true }
    ) -> [StrengthSourceTally] {
        let week = (0..<TrainerEngineConstants.daysPerWeek).map { start.adding(days: $0) }
        let planned = Dictionary(grouping: sessions) { start.firstDay(onISOWeekday: $0.weekday) }.mapValues(\.count)
        var spare = credits(done: done.filter { week.contains($0.key) }, planned: planned)
        var exact: [TrainerStrengthSource: Int] = [:]
        for source in TrainerStrengthSource.allCases {
            for session in sessions where session.source == source {
                let day = start.firstDay(onISOWeekday: session.weekday)
                guard let left = spare[day], left > 0 else { continue }
                spare[day] = left - 1
                exact[source, default: 0] += 1
            }
        }
        var extra: [TrainerStrengthSource: Int] = [:]
        for source in TrainerStrengthSource.allCases {
            let missing = sessions.filter { $0.source == source }.count - (exact[source] ?? 0)
            for _ in 0..<max(0, missing) {
                let days = spare.filter { $0.value > 0 }.keys.sorted()
                guard let free = source == .mfit ? days.first { !isPlanActive($0) } ?? days.first : days.first(where: isPlanActive) else { break }
                spare[free, default: 0] -= 1
                extra[source, default: 0] += 1
            }
        }
        return TrainerStrengthSource.allCases.compactMap { source in
            let planned = sessions.filter { $0.source == source }.count
            guard planned > 0 else { return nil }
            return StrengthSourceTally(source: source, done: (exact[source] ?? 0) + (extra[source] ?? 0), planned: planned)
        }
    }

    static func credits(done: [Day: Int], planned: [Day: Int]) -> [Day: Int] {
        Dictionary(uniqueKeysWithValues: done.map { day, count in (day, min(count, max(1, planned[day] ?? 0))) })
    }
}
