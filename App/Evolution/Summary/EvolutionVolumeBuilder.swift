import Insights
import LoopCore

enum EvolutionVolumeBuilder {
    private typealias C = EvolutionVolumeConstants

    static func firstWeek(windowStart: Day, period: MetricPeriod) -> Day {
        let week = windowStart.weekStart
        return week < windowStart && C.closedStartPeriods.contains(period) ? week.adding(days: C.daysPerWeek) : week
    }

    static func firstMonth(windowStart: Day, period: MetricPeriod) -> Day {
        let month = Day(year: windowStart.year, month: windowStart.month, day: 1)
        guard month < windowStart, C.closedStartPeriods.contains(period) else { return month }
        return nextMonth(month)
    }

    static func make(kilometers: [Day: Double], windowStart: Day, period: MetricPeriod, today: Day) -> EvolutionVolume {
        EvolutionVolume(
            weekly: summary(
                kilometers, starts: starts(from: firstWeek(windowStart: windowStart, period: period), through: today) { $0.adding(days: C.daysPerWeek) },
                recentDays: C.daysPerWeek, today: today, bucket: \.weekStart
            ),
            monthly: summary(
                kilometers, starts: starts(from: firstMonth(windowStart: windowStart, period: period), through: today, next: nextMonth),
                recentDays: C.recentMonthDays, today: today
            ) { Day(year: $0.year, month: $0.month, day: 1) }
        )
    }

    static func phases(bars: [EvolutionVolumeBar], plan: TrainerPlan?) -> [EvolutionPhaseSegment] {
        guard let plan else { return [] }
        var segments: [EvolutionPhaseSegment] = []
        for (index, bar) in bars.enumerated() {
            guard let week = plan.week(displayedFrom: bar.start) else { continue }
            let name = week.isRecovery ? C.lightName : WatchFaceConstants.phaseNames[week.phase] ?? ""
            let isCurrent = index == bars.count - 1
            if let last = segments.last, last.name == name, last.end == index - 1 {
                segments[segments.count - 1] = EvolutionPhaseSegment(name: name, start: last.start, end: index, isLight: week.isRecovery, isCurrent: isCurrent)
            } else {
                segments.append(EvolutionPhaseSegment(name: name, start: index, end: index, isLight: week.isRecovery, isCurrent: isCurrent))
            }
        }
        return segments
    }

    private static func nextMonth(_ day: Day) -> Day {
        day.month == C.monthsPerYear ? Day(year: day.year + 1, month: 1, day: 1) : Day(year: day.year, month: day.month + 1, day: 1)
    }

    private static func starts(from first: Day, through today: Day, next: (Day) -> Day) -> [Day] {
        var result: [Day] = []
        var day = first
        while day <= today {
            result.append(day)
            day = next(day)
        }
        return result
    }

    private static func summary(_ kilometers: [Day: Double], starts: [Day], recentDays: Int, today: Day, bucket: (Day) -> Day) -> EvolutionVolumeSummary {
        var totals: [Day: Double] = [:]
        for (day, value) in kilometers { totals[bucket(day), default: 0] += value }
        let recent = (0..<recentDays).reduce(0) { $0 + (kilometers[today.adding(days: -$1)] ?? 0) }
        return EvolutionVolumeSummary(recent: recent, bars: starts.map { EvolutionVolumeBar(start: $0, kilometers: totals[$0] ?? 0) })
    }
}
