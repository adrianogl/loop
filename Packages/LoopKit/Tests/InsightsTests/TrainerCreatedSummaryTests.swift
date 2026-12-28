import Foundation
import Testing
import LoopCore
@testable import Insights

@Suite struct TrainerCreatedSummaryTests {
    private let start = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let closing = "Os treinos de cada semana saem no fechamento da anterior."

    @Test func aFocusPlanListsItsPhasesAndSaysWhenTheWeeksComeOut() throws {
        let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)
        let settings = TrainerCycleSettings(
            focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 95_000
        )
        let plan = TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Performance", cycle: settings), structure: TrainerEngine.suggestedStructure(days),
            strength: [], history: TrainerHistory(runs: []), today: start, now: now, startMeters: 60_000, peakMeters: 70_000, dayPreference: days
        )

        #expect(plan.versions.first?.summary == "Plano de 12 semanas para Performance: base, construção e específico. \(closing)")
    }

    @Test func aRacePlanKeepsTheSentenceBeforeTheBlockStart() throws {
        let plan = TrainerEngine.create(
            target: TrainerTarget(kind: .race, name: "Meia", date: start.adding(days: 16 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700),
            structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: []), today: start, now: now,
            startMeters: 60_000, peakMeters: 75_000
        )
        let summary = try #require(plan.versions.first?.summary)

        #expect(summary.contains(" e polimento. \(closing)"))
        #expect(!summary.contains("15 dias"))
    }

    @Test func phasesReadNaturallyWithOneTwoOrMoreNames() {
        #expect(TrainerEngineText.phasesList([.base, .base]) == "base")
        #expect(TrainerEngineText.phasesList([.base, .taper]) == "base e polimento")
        #expect(TrainerEngineText.phasesList([.general, .base, .build, .specific, .taper]) == "base geral, base, construção, específico e polimento")
        #expect(TrainerEngineText.createdSummary(weeks: 4, target: "Manutenção", phases: "base") == "Plano de 4 semanas para Manutenção: base. \(closing)")
    }
}
