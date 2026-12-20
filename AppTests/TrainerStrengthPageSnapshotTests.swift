import Foundation
import Insights
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerStrengthPageSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static let week: [TrainerStrengthWeekRow] = [
        TrainerStrengthWeekRow(id: "1", weekday: "seg", title: "Superiores", origin: TrainerStrengthText.originMFIT),
        TrainerStrengthWeekRow(id: "2", weekday: "ter", title: "Mobilidade · 20 min", origin: TrainerStrengthText.originPlan, route: .strength),
        TrainerStrengthWeekRow(id: "3", weekday: "qua", title: "MMII", origin: TrainerStrengthText.originMFIT),
        TrainerStrengthWeekRow(id: "4", weekday: "qui", title: "Corpo inteiro · 45 min", origin: ClaudeText.source, route: .strength),
        TrainerStrengthWeekRow(id: "5", weekday: "sex", title: "Full Body", origin: TrainerStrengthText.originMFIT),
    ]

    private static let sources: [TrainerStrengthSourceRow] = [
        TrainerStrengthSourceRow(title: StrengthPlanText.cardLabel, detail: "Mobilidade para corrida · ter e qui", value: "semana 5 de 12"),
        TrainerStrengthSourceRow(title: StrengthPlanText.mfitLabel, detail: "Superiores, MMII e Full Body", value: "professor · seg, qua e sex"),
    ]

    private static func render(_ name: String, scheme: ColorScheme = .dark, _ view: some View) throws {
        let renderer = ImageRenderer(content: VStack(alignment: .leading, spacing: TrainerStrengthConstants.rowSpacing) { view }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, 16)
            .frame(width: 390)
            .background(BrandColors.background)
            .environment(\.colorScheme, scheme))
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        #expect(image.size.width == 390)
        if let output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
            try data.write(to: output.appending(path: "strength-page-\(name).png"))
        }
    }

    private static var page: some View {
        Group {
            DSSectionTitle(TrainerStrengthText.weekSection)
            TrainerStrengthWeekCard(rows: week)
            TrainerStrengthPendingCard(
                title: TrainerStrengthText.pendingSuggestion,
                summary: "ter, qui e sáb: Mobilidade e core · leve · 25 min · academia",
                primary: TrainerStrengthText.useSuggestion, onPrimary: {}
            ) {
                Image(systemName: TrainerStrengthConstants.suggestionSymbol).foregroundStyle(BrandColors.strength)
            }
            TrainerStrengthSourcesCard(rows: sources, onPlan: {})
        }
    }

    @Test func pageWithSuggestion() throws {
        try Self.render("1-suggestion-dark", Self.page)
        try Self.render("1-suggestion-light", scheme: .light, Self.page)
    }

    @Test func claudeProposal() throws {
        try Self.render("2-claude", TrainerStrengthPendingCard(
            title: ClaudeText.inboxTitle, summary: "\"Semana de prova: quinta só com mobilidade curta.\"",
            detail: ClaudeText.inboxCount(total: 2, valid: 1) + TrainerStrengthText.detailSeparator + "há 2 horas",
            primary: ClaudeText.review, onPrimary: {}, secondary: ClaudeText.discard, onSecondary: {}
        ) {
            BrandLogoView(service: .claude, size: ClaudeConstants.logoSize)
        })
    }

    @Test func emptyWeekAndNoPlan() throws {
        try Self.render("3-empty", Group {
            TrainerStrengthWeekCard(rows: [])
            TrainerStrengthSourcesCard(rows: [TrainerStrengthSourceRow(title: StrengthPlanText.cardLabel, value: TrainerStrengthText.planCreate)], onPlan: {})
        })
    }

    @Test func suggestionSummaryCollapsesEqualDays() {
        let sessions = [2, 4, 6].map {
            TrainerStrengthSession(weekday: $0, group: .core, legLoad: .light, name: "", source: .trainer, intensity: .light, minutes: 25, place: .gym)
        }
        #expect(TrainerStrengthText.suggestionSummary(sessions) == "ter, qui e sáb: Mobilidade e core · leve · 25 min · academia")
    }
}
