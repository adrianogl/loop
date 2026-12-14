import Foundation
import Insights
import SwiftUI
import Testing
import TrainingCore
@testable import loop

@MainActor
@Suite struct TrainerAdjustSnapshotTests {
    private static let thursday = Day(year: 2026, month: 12, day: 3)

    @Test func proposalCard() throws {
        let rows = [
            TrainerAdjustRow(
                day: Self.thursday, label: TrainerAdjustText.rowLabel(Self.thursday),
                before: TrainerAdjustCell(title: "Rodagem · 8 km", detail: "5:10–5:30/km"),
                after: TrainerAdjustCell(title: TrainerText.restTitle, detail: "")
            ),
            TrainerAdjustRow(
                day: Self.thursday.adding(days: 1), label: TrainerAdjustText.rowLabel(Self.thursday.adding(days: 1)),
                before: TrainerAdjustCell(title: TrainerText.restTitle, detail: ""),
                after: TrainerAdjustCell(title: "Rodagem · 8 km", detail: "5:10–5:30/km")
            ),
        ]
        let proposal = TrainerAdjustProposal(
            action: .swap(TrainerChatSwap(first: Self.thursday, second: Self.thursday.adding(days: 1))),
            summary: "Troca de quinta com sexta, feita por você.", scope: TrainerAdjustText.thisWeek, rows: rows, hiddenRows: 0, warning: nil
        )

        #expect(rows[0].label == "Qui 3")
        try TrainerDaysVolumeSnapshotTests.save(TrainerAdjustProposalCard(proposal: proposal, showsWatchNote: true), name: "trainer-adjust-proposal")
    }

    @Test func recloseCardWithDayChoices() throws {
        var rows = [
            TrainerAdjustRow(
                day: Self.thursday, label: TrainerAdjustText.rowLabel(Self.thursday),
                before: TrainerAdjustCell(title: "VO2 · 10 km", detail: "5 × 1 km a 3:50–3:56"),
                after: TrainerAdjustCell(title: "Leve · 8 km", detail: "5:20–5:40/km")
            ),
            TrainerAdjustRow(
                day: Self.thursday.adding(days: 2), label: TrainerAdjustText.rowLabel(Self.thursday.adding(days: 2)),
                before: TrainerAdjustCell(title: "Longão · 20 km", detail: "4:50–5:04/km"),
                after: TrainerAdjustCell(title: "Longão · 18 km", detail: "4:50–5:04/km")
            ),
        ]
        rows[0].reason = "A semana segura o volume e troca o VO2 por um leve."
        rows[1].reason = "O próximo longão fica 2 km menor."
        let proposal = TrainerAdjustProposal(
            action: .reclose(6), summary: "Fechamento da semana 6 refeito. \(TrainerAdjustText.chooseDays)", scope: TrainerAdjustText.thisWeek,
            rows: rows, hiddenRows: 0, warning: nil, choosesDays: true
        )
        let card = TrainerAdjustProposalCard(proposal: proposal, showsWatchNote: false, keptDays: .constant([Self.thursday]))

        try TrainerDaysVolumeSnapshotTests.save(card, name: "trainer-adjust-reclose")
    }
}
