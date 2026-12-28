import Foundation
import Insights
import LoopCore

extension TrainerModel {
    func weekStrength(from start: Day) -> [Day: DSWeekStrength] {
        let key = TrainerWeekStrengthKey(
            start: start, day: currentDay, revision: weekRevision, pauses: mfitPauses, external: externalWorkouts, sessions: legacyStrengthSessions,
            claude: claudeStore.storedData(), prefs: TrainerStrengthPrefsStore().storedData(), programModifiedAt: StrengthProgramStore().modifiedAt()
        )
        if let cache = weekStrengthCache, cache.key == key { return cache.value }
        let value = makeWeekStrength(from: start)
        weekStrengthCache = (key, value)
        return value
    }

    private func makeWeekStrength(from start: Day) -> [Day: DSWeekStrength] {
        let days = (0..<TrainerConstants.weekdayCount).map { start.adding(days: $0) }
        let done = Dictionary(grouping: history.strength.filter(\.counts), by: \.day)
        let planned = Dictionary(uniqueKeysWithValues: days.map { day in
            (day, strengthLines(on: day).map { TrainerWeekStrength(dayIso: day.iso, line: $0) })
        })
        let previews = strengthPreviews(days.filter { done[$0] == nil }.flatMap { planned[$0] ?? [] })
        return days.reduce(into: [:]) { result, day in
            let sessions = planned[day] ?? []
            if let activities = done[day] {
                let names = sessions.isEmpty ? activities.map(\.name) : sessions.map(\.name)
                let seconds = activities.reduce(0) { $0 + $1.seconds }
                result[day] = DSWeekStrength(
                    title: names.joined(separator: TrainerWeekStrengthConstants.nameSeparator),
                    minutes: Int((seconds / StrengthConstants.secondsPerMinute).rounded()), isDone: true
                )
            } else if !sessions.isEmpty {
                let minutes = sessions.map { previews[$0.id]?.minutes }
                result[day] = DSWeekStrength(
                    title: sessions.map(\.name).joined(separator: TrainerWeekStrengthConstants.nameSeparator),
                    minutes: minutes.contains(nil) ? nil : minutes.compactMap { $0 }.reduce(0, +), isDone: false
                )
            }
        }
    }

    private func strengthLines(on day: Day) -> [TrainerStrengthLine] {
        if let row = row(for: day.iso) { return row.strength }
        let teacher = replacesMFIT(on: day) ? [] : mfitSessions(on: day)
        return (teacher + trainerSessions(on: day)).map { TrainerStrengthLine(id: $0.id, name: $0.name, isDone: false, source: $0.source) }
    }
}
