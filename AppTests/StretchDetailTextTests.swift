import Foundation
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct StretchDetailTextTests {
    private typealias F = StretchDetailFixtures

    @Test func slowerKilometerExplainsTheClimb() throws {
        let section = try #require(F.sections(F.easy, name: "Rodagem 10 km").first)
        let summary = StretchDetailText.summary(section.efforts[1], section: section)
        #expect(summary.lead.hasPrefix("6 s mais lento que o alvo, com "))
        #expect(summary.lead.hasSuffix(" m de subida."))
        #expect(summary.rest.hasPrefix("No plano, equivale a "))
        let numbers = StretchDetailText.numbers(section.efforts[1], section: section)
        #expect(numbers.map(\.caption) == ["FC média, Z2", "FC máxima", "desnível", "cadência", "passada", "contato com o solo"])
        #expect(numbers[5].value.hasSuffix(" ms"))
        #expect(numbers[4].value.contains(","))
        #expect(StretchDetailText.curves(section.efforts[1], section: section).map(\.title) == ["ritmo no km", "FC no km"])
    }

    @Test func repeatShowsTheDropInThePause() throws {
        let section = try #require(F.sections(F.threshold, name: "Limiar 10 km").first { $0.kind == .repeats })
        let fourth = section.efforts[3]
        let summary = StretchDetailText.summary(fourth, section: section)
        #expect(summary.lead.contains("mais rápido que o alvo"))
        #expect(summary.rest == "Foi o tiro mais rápido dos 6.")
        let pause = try #require(StretchDetailText.numbers(fourth, section: section).first { $0.caption == "na pausa de 1:00" })
        #expect(pause.value.hasPrefix("−") && pause.value.hasSuffix(" bpm"))
        #expect(pause.note?.hasPrefix("de 174 para ") == true)
        #expect(StretchDetailText.curves(fourth, section: section).count == 2)
    }

    @Test func withoutTheWatchDataOnlyTheHeartRateRemains() throws {
        let section = try #require(WorkoutSectionBuilderTests.sections(WorkoutPageFixtures.easy, name: "Rodagem 10 km").first)
        #expect(section.efforts.allSatisfy { $0.detail == nil })
        #expect(StretchDetailText.curves(section.efforts[0], section: section).isEmpty)
        #expect(StretchDetailText.numbers(section.efforts[0], section: section).map(\.caption) == ["FC média, Z2", "FC máxima"])
    }

    @Test func runWithoutTargetComparesWithTheAverage() throws {
        let section = try #require(WorkoutSectionBuilderTests.sections(WorkoutPageFixtures.free, name: nil).first)
        let summary = StretchDetailText.summary(section.efforts[0], section: section)
        #expect(summary.lead == "8 s mais lento que a média.")
        #expect(summary.rest.isEmpty)
    }
}
