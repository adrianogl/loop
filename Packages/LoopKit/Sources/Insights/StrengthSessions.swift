public enum StrengthSessions {
    public static func merge(mfit: [TrainerStrengthSession], into current: [TrainerStrengthSession]) -> [TrainerStrengthSession] {
        let tagged = mfit.map { session -> TrainerStrengthSession in
            var copy = session
            copy.source = .mfit
            return copy
        }
        let mfitDays = Set(tagged.map(\.weekday))
        let trainer = current.filter { $0.source == .trainer && !mfitDays.contains($0.weekday) }
        return (trainer + tagged).sorted { $0.weekday < $1.weekday }
    }

    public static func sameMFIT(_ mfit: [TrainerStrengthSession], _ current: [TrainerStrengthSession]) -> Bool {
        let key: (TrainerStrengthSession) -> String = { "\($0.weekday)|\($0.group.rawValue)|\($0.legLoad.rawValue)|\($0.name)" }
        return mfit.map(key).sorted() == current.filter { $0.source == .mfit }.map(key).sorted()
    }

    public static func isHeavyLegs(_ session: TrainerStrengthSession, context: StrengthContext = StrengthContext()) -> Bool {
        guard session.source == .trainer else { return session.legLoad == .heavy }
        return ClaudeStrengthValidator.isHeavyLegs(StrengthGenerator.workout(for: session, context: context))
    }

    public static func legLoad(
        group: TrainerStrengthGroup, intensity: TrainerStrengthIntensity, minutes: Int = TrainerStrengthSession.defaultMinutes, place: StrengthPlace = .gym
    ) -> TrainerStrengthLoad {
        let session = TrainerStrengthSession(weekday: 1, group: group, legLoad: .light, name: "", intensity: intensity, minutes: minutes, place: place)
        return isHeavyLegs(session) ? .heavy : .light
    }
}

public enum StrengthSuggestion {
    public static func suggest(_ sessions: [TrainerStrengthSession], structure: [Int: TrainerDayKind]) -> [TrainerStrengthSession] {
        let complementing = sessions.contains { $0.source == .mfit }
        var legsTaken = sessions.contains { $0.source == .mfit && $0.legLoad == .heavy }
        let suggested = sessions.sorted { $0.weekday < $1.weekday }.map { session in
            guard session.source == .trainer else { return session }
            var copy = session
            let (group, intensity) = focus(for: session.weekday, structure: structure, complementing: complementing, legsTaken: legsTaken)
            if group == .lower { legsTaken = true }
            copy.group = group
            copy.intensity = intensity
            if group == .core {
                copy.minutes = StrengthSessionConstants.mobilityMinutes
            }
            copy.legLoad = StrengthSessions.legLoad(group: group, intensity: intensity, minutes: copy.minutes, place: copy.place)
            return copy
        }
        guard !complementing, !legsTaken, let weekday = legsWeekday(sessions, structure: structure) else { return suggested }
        return suggested.map { session in
            guard session.weekday == weekday, let original = sessions.first(where: { $0.id == session.id }) else { return session }
            var copy = original
            copy.group = .lower
            copy.intensity = .moderate
            copy.legLoad = StrengthSessions.legLoad(group: .lower, intensity: .moderate, minutes: copy.minutes, place: copy.place)
            return copy
        }
    }

    private static func legsWeekday(_ sessions: [TrainerStrengthSession], structure: [Int: TrainerDayKind]) -> Int? {
        let long = structure.first { $0.value == .long }?.key
        return sessions.filter { $0.source == .trainer && !isQuality($0.weekday, structure) }.map(\.weekday).sorted().max { first, second in
            let left = daysToQuality(first, structure), right = daysToQuality(second, structure)
            return left == right ? distance(first, from: long) < distance(second, from: long) : left < right
        }
    }

    static func daysToQuality(_ weekday: Int, _ structure: [Int: TrainerDayKind]) -> Int {
        (1...StrengthSessionConstants.weekdays).first { isQuality(offset(weekday, $0), structure) } ?? StrengthSessionConstants.weekdays
    }

    private static func distance(_ weekday: Int, from long: Int?) -> Int {
        guard let long else { return 0 }
        let days = abs(weekday - long)
        return min(days, StrengthSessionConstants.weekdays - days)
    }

    public static func freeWeekday(_ sessions: [TrainerStrengthSession], structure: [Int: TrainerDayKind], avoidingEves: Bool) -> Int? {
        let used = Set(sessions.map(\.weekday))
        let free = (1...StrengthSessionConstants.weekdays).filter { !used.contains($0) }
        guard avoidingEves else { return free.first }
        return free.first { !isQuality($0, structure) && daysToQuality($0, structure) > 1 }
            ?? free.first { !isQuality($0, structure) } ?? free.first
    }

    private static func focus(for weekday: Int, structure: [Int: TrainerDayKind], complementing: Bool, legsTaken: Bool) -> (TrainerStrengthGroup, TrainerStrengthIntensity) {
        if complementing { return (.core, .light) }
        if isQuality(weekday, structure) || isQuality(offset(weekday, 1), structure) { return (.core, .light) }
        if isQuality(offset(weekday, 2), structure) || legsTaken { return (.upper, .moderate) }
        return (.lower, .heavy)
    }

    static func isQuality(_ weekday: Int, _ structure: [Int: TrainerDayKind]) -> Bool {
        structure[weekday].map(StrengthSessionConstants.qualityKinds.contains) ?? false
    }

    static func offset(_ weekday: Int, _ days: Int) -> Int {
        (weekday - 1 + days) % StrengthSessionConstants.weekdays + 1
    }
}
