import Foundation
import Insights
import SwiftUI
import Testing
import TrainingCore
@testable import trAIning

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
}
