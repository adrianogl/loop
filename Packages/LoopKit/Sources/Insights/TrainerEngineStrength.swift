import Foundation
import LoopCore

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

extension TrainerStrengthDone {
    public var counts: Bool { seconds >= C.strengthMinimumSeconds }
}

extension TrainerHistory {
    public var strengthDoneDays: Set<Day> { Set(strength.filter(\.counts).map(\.day)) }

    public var strengthDoneCounts: [Day: Int] {
        Dictionary(grouping: strength.filter(\.counts), by: \.day).mapValues(\.count)
    }
}

extension TrainerEngine {
    public static func detectStrength(history: TrainerHistory, today: Day) -> [TrainerStrengthSession] {
        let since = today.adding(days: -C.strengthWindowDays)
        let recent = history.strength.filter { $0.day > since && $0.day <= today }
        let byWeekday = Dictionary(grouping: recent) { weekdayNumber($0.day) }
        return byWeekday.keys.sorted().compactMap { weekday in
            let items = byWeekday[weekday] ?? []
            guard Set(items.map(\.day)).count >= C.strengthMinimumDays else { return nil }
            let name = mostCommon(items.map(\.name))
            let kind = classifyStrength(name: name)
            return TrainerStrengthSession(
                weekday: weekday, group: kind.group, legLoad: kind.load,
                name: kind.matched ? T.strengthGroupName(kind.group) : name
            )
        }
    }

    public static func strengthStatus(
        day: Day, plan: TrainerPlan, history: TrainerHistory, isShown: (TrainerStrengthSession) -> Bool = { _ in true }
    ) -> [(session: TrainerStrengthSession, done: TrainerStrengthDone?)] {
        let weekday = weekdayNumber(day)
        let done = history.strength.filter { $0.day == day && $0.counts }
        let sessions = plan.strength.filter { $0.weekday == weekday && isShown($0) }
        let order = TrainerStrengthSource.allCases.flatMap { source in sessions.filter { $0.source == source } }
        return sessions.map { session in
            let position = order.firstIndex { $0.id == session.id } ?? 0
            return (session: session, done: done.indices.contains(position) ? done[position] : nil)
        }
    }

    static func weekdayNumber(_ day: Day) -> Int {
        day.isoWeekday
    }

    static func classifyStrength(name: String) -> TrainerStrengthKind {
        let normalized = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
        func matches(_ words: [String]) -> Bool { words.contains { normalized.contains($0) } }
        if matches(C.lowerWords) { return TrainerStrengthKind(group: .lower, load: .heavy, matched: true) }
        if matches(C.upperWords) { return TrainerStrengthKind(group: .upper, load: .light, matched: true) }
        if matches(C.fullBodyWords) { return TrainerStrengthKind(group: .fullBody, load: .light, matched: true) }
        if matches(C.coreWords) { return TrainerStrengthKind(group: .core, load: .light, matched: true) }
        return TrainerStrengthKind(group: .fullBody, load: .light, matched: false)
    }

    private static func mostCommon(_ names: [String]) -> String {
        let counts = Dictionary(grouping: names) { $0 }.mapValues(\.count)
        return counts.max { left, right in
            left.value != right.value ? left.value < right.value : left.key > right.key
        }?.key ?? ""
    }

    static func withPlannedMeters(
        _ weeks: [TrainerWeek], workouts: [TrainerWorkout], structure: [Int: TrainerDayKind], target: TrainerTarget,
        history: TrainerHistory, today: Day, paces: TrainerPaces
    ) -> [TrainerWeek] {
        weeks.map { week in
            guard week.start >= today.isoWeekStart else { return week }
            var result = week
            result.plannedMeters = (1...C.daysPerWeek).reduce(0.0) { total, weekday in
                let day = week.start.adding(days: weekday - 1)
                guard let workout = workouts.first(where: { $0.day == day }) else {
                    return total + estimatedMeters(
                        weekday: weekday, day: day, week: week, weeks: weeks, structure: weekStructure(structure, week: week),
                        target: target, history: history, today: today, paces: paces
                    )
                }
                return total + workout.totalMeters
            }
            return result
        }
    }

    private static func estimatedMeters(
        weekday: Int, day: Day, week: TrainerWeek, weeks: [TrainerWeek], structure: [Int: TrainerDayKind], target: TrainerTarget,
        history: TrainerHistory, today: Day, paces: TrainerPaces
    ) -> Double {
        let kind = structure[weekday] ?? .off
        if let raceDay = target.date, raceDay.isoWeekStart == week.start {
            if day == raceDay { return target.distanceMeters ?? 0 }
            return raceWeekDays(week: week, structure: structure, target: target).contains(weekday) ? C.raceWeekEasyMeters : 0
        }
        switch kind {
        case .long: return week.longMeters
        case .threshold, .vo2max: return qualityMeters(qualitySession(kind, week: week, weeks: weeks, target: target, paces: paces, lowered: false))
        case .easy:
            return easyMeters(
                weekday: weekday,
                share: easyShare(week: week, weeks: weeks, target: target, structure: structure, history: history, today: today, paces: paces)
            )
        case .optionalEasy:
            return easyShare(week: week, weeks: weeks, target: target, structure: structure, history: history, today: today, paces: paces).optional
        case .off, .race: return 0
        }
    }
}
