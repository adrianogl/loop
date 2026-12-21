import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerVolumeSuggestionSnapshotTests {
    @Test func volumeSuggestionBox() throws {
        let light = Day(year: 2026, month: 11, day: 16)
        let base = TrainerNormalVolume(meters: 55_000, excluded: [TrainerExcludedWeek(start: light, reason: .light)], fromNormalWeeks: true)
        let suggestion = TrainerVolumeSuggestion(startMeters: 55_000, peakMeters: 68_000, limit: .growth, base: base)
        let card = VStack(alignment: .leading, spacing: 8) {
            TrainerVolumeSuggestionBox(suggestion: suggestion, inUse: false) {}
            DSSectionTitle(TrainerText.startTitle)
            Stepper(TrainerText.weeklyValue(60), value: .constant(60), in: 0...200)
            Text(TrainerText.normalAverage(base)).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        .brandCard()
        try TrainerDaysVolumeSnapshotTests.save(card, name: "trainer-volume-suggestion")
    }
}
