import Metrics
import LoopCore

private typealias C = TrainingEffortConstants

private func recentSessions(_ sessions: [TrainingSession], minimumMeters: Double, today: Day) -> [TrainingSession] {
    Array(
        sessions
            .filter { $0.day <= today && $0.day >= trainingHistoryStart(on: today) && $0.work.meters >= minimumMeters }
            .sorted { $0.day > $1.day }
            .prefix(C.sessions)
    )
}

public func trainingHistoryStart(on day: Day) -> Day {
    day.adding(days: -C.windowDays)
}

func trainingEffort(_ rule: TrainingEffortRule, sessions: [TrainingSession], today: Day) -> Effort? {
    let recent = recentSessions(sessions, minimumMeters: rule.minimumMeters, today: today)
    guard let latest = recent.first, let pace = median(recent.map(\.work.pace)) else { return nil }
    let seconds = (pace + rule.paceOffset) * rule.distance / C.metersPerKilometer
    return Effort(distance: rule.distance, seconds: seconds, day: latest.day, kind: rule.effortKind)
}

func trainingEffortHistory(_ rule: TrainingEffortRule, sessions: [TrainingSession], today: Day) -> [Effort] {
    let changes = Set(sessions.flatMap { [$0.day, $0.day.adding(days: C.windowDays + 1)] }).filter { $0 <= today }.sorted()
    return changes.enumerated().compactMap { index, day in
        guard var effort = trainingEffort(rule, sessions: sessions, today: day) else { return nil }
        effort.activeFrom = day
        effort.activeUntil = index + 1 < changes.count ? changes[index + 1].adding(days: -1) : nil
        return effort
    }
}

public func thresholdWorkPace(_ sessions: [TrainingSession], on day: Day) -> Double? {
    median(recentSessions(sessions, minimumMeters: C.threshold.minimumMeters, today: day).map(\.work.pace))
}

public func thresholdRaceSeconds(workPace: Double, raceDistance: Double) -> Double {
    let rule = C.threshold
    let seconds = (workPace + rule.paceOffset) * rule.distance / C.metersPerKilometer
    return raceEquivalent(seconds: seconds, from: rule.distance, to: raceDistance)
}
