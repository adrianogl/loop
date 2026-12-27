import Foundation
import LoopCore

private typealias C = TrainerPlanProfileConstants

extension TrainerEngine {
    public static func weeklyRunMeters(_ activities: [HistoryBadgeActivity]) -> [Day: Double] {
        activities.filter(\.isRun).reduce(into: [:]) { $0[$1.day.isoWeekStart, default: 0] += $1.meters }
    }

    public static func profile(of plan: TrainerPlan, weeklyMeters: [Day: Double], today: Day) -> TrainerPlanProfile? {
        let current = today.isoWeekStart
        let past = weeklyMeters.filter { $0.key < current && $0.value > 0 }
        guard let first = past.keys.min() else { return nil }
        let recorded = first.days(until: current) / TrainerEngineConstants.daysPerWeek
        let recent = (1...min(max(recorded, 1), C.averageWeeks)).map { past[current.adding(days: -$0 * TrainerEngineConstants.daysPerWeek)] ?? 0 }
        let average = recent.reduce(0, +) / Double(recent.count)
        let regular = plan.ownWeeks.filter { !$0.isRecovery && $0.phase != .taper }
        guard average > 0, let largest = weeklyMeters.values.max(), !regular.isEmpty else { return nil }
        let peak = regular.map(\.plannedMeters).max() ?? 0
        let quality = regular.map { qualityPerWeek(weekStructure(plan.structure, week: $0)) }
        let long = plan.workouts.filter { $0.kind == .long }.map(\.totalMeters).max() ?? 0
        let longSeconds = long / TrainerEngineConstants.metersPerKilometer * plan.paces.long
        let perWeek = Double(quality.reduce(0, +)) / Double(quality.count)
        let volume = peak > largest ? C.volumeLimits.count + 2 : level(peak / largest, C.volumeLimits)
        let intensity = level(perWeek, C.intensityLimits)
        return TrainerPlanProfile(
            peakMeters: peak, largestWeekMeters: largest, averageMeters: average, qualityPerWeek: perWeek,
            qualityWeeks: quality.filter { $0 > 0 }.count, weeks: quality.count, longMeters: long, longSeconds: longSeconds, volumeLevel: volume,
            intensityLevel: intensity, longLevel: level(longSeconds, C.longLimits), increaseLevel: level(peak / average - 1, C.increaseLimits),
            character: character(volume: volume, intensity: intensity)
        )
    }

    static func character(volume: Int, intensity: Int) -> TrainerPlanCharacter {
        switch (volume >= C.highLevel, intensity >= C.highLevel) {
        case (true, true): .heavy
        case (true, false): .volume
        case (false, true): .intensity
        case (false, false): volume == 1 && intensity == 1 ? .light : .balanced
        }
    }

    private static func level(_ value: Double, _ limits: [Double]) -> Int { limits.filter { value >= $0 }.count + 1 }
}
