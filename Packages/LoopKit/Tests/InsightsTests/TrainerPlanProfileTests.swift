import Foundation
import LoopCore
import Testing
@testable import Insights

@Suite struct TrainerPlanProfileTests {
    private let today = Day(year: 2026, month: 11, day: 9)

    private func plan(_ focus: TrainerFocus = .performance, start: Double = 72_000, peak: Double = 85_000) -> TrainerPlan {
        let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Ciclo", cycle: TrainerCycleSettings(
                focus: focus, referenceMeters: focus == .performance ? 10_000 : nil, weeks: 12, continuous: true, increaseMeters: 5_000,
                maximumPeakMeters: 95_000
            )),
            structure: TrainerEngine.suggestedStructure(days), strength: [], history: TrainerHistory(runs: []), today: today,
            now: Date(timeIntervalSince1970: 1_800_000_000), startMeters: start, peakMeters: peak, dayPreference: days,
            paceOverrides: [.easy: 300, .long: 300, .threshold: 250]
        )
    }

    private func weeks(_ meters: Double, largest: Double) -> [Day: Double] {
        var result = Dictionary(uniqueKeysWithValues: (1...8).map { (today.adding(days: -7 * $0), meters) })
        result[today.adding(days: -7 * 30)] = largest
        return result
    }

    @Test func highVolumeWithTwoStrongWorkoutsIsHeavy() throws {
        let profile = try #require(TrainerEngine.profile(of: plan(), weeklyMeters: weeks(58_000, largest: 90_000), today: today))

        #expect(profile.character == .heavy)
        #expect(profile.volumeLevel == 3)
        #expect(profile.intensityLevel == 3)
        #expect(profile.qualityPerWeek == 2)
        #expect(profile.increaseLevel == 4)
        #expect(profile.longMeters == 25_000)
        #expect(profile.longLevel == 3)
    }

    @Test func aPeakAboveTheLargestWeekIsVeryHigh() throws {
        let profile = try #require(TrainerEngine.profile(of: plan(), weeklyMeters: weeks(58_000, largest: 75_000), today: today))
        #expect(profile.volumeLevel == 4)
    }

    @Test func theFocusChangesTheCharacter() {
        let past = weeks(80_000, largest: 90_000)
        #expect(TrainerEngine.profile(of: plan(.volume), weeklyMeters: past, today: today)?.character == .volume)
        #expect(TrainerEngine.profile(of: plan(.comeback, start: 40_000, peak: 55_000), weeklyMeters: past, today: today)?.character == .light)
        #expect(TrainerEngine.profile(of: plan(start: 60_000, peak: 70_000), weeklyMeters: past, today: today)?.character == .intensity)
        #expect(TrainerEngine.profile(of: plan(.maintenance, start: 70_000, peak: 70_000), weeklyMeters: past, today: today)?.character == .balanced)
    }

    @Test func withoutRecentRunsThereIsNoProfile() {
        #expect(TrainerEngine.profile(of: plan(), weeklyMeters: [:], today: today) == nil)
        #expect(TrainerEngine.profile(of: plan(), weeklyMeters: [today: 20_000], today: today) == nil)
    }
}
