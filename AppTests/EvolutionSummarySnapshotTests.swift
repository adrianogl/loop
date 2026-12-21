import Foundation
import Insights
import Narrative
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct EvolutionSummarySnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static let overall = OverallState(
        indicators: [
            Indicator(kind: .racePrediction, today: 5_457, delta: -86, goalGap: nil, trend: .better),
            Indicator(kind: .vo2max, today: 57.4, delta: 0.7, goalGap: nil, trend: .better),
            Indicator(kind: .fitness, today: 137, delta: 44, goalGap: nil, trend: .better),
            Indicator(kind: .zone2Pace, today: 300, delta: 4, goalGap: nil, trend: .worse),
            Indicator(kind: .thresholdPace, today: 248, delta: -2, goalGap: nil, trend: .same),
            Indicator(kind: .monthlyVolume, today: 242, delta: 91, goalGap: nil, trend: .better),
        ],
        facts: OverallFacts(verdict: .better, improved: 4, worsened: 1, total: 6, goalGapSeconds: nil, raceDayGapSeconds: nil)
    )

    private static func render(_ name: String, scheme: ColorScheme) throws {
        let outlook = TodaySummary.empty.race
        var facts = overall.facts
        facts.worsenedNote = EvolutionText.worsenedNote(overall: overall, outlook: outlook)
        let content = VStack(alignment: .leading, spacing: 8) {
            Text(TodayConstants.syncUpdatedNow).font(.footnote).foregroundStyle(BrandColors.dim)
            DSAnswerHeadline(
                primary: EvolutionSummaryText.headlinePrimary(EvolutionText.verdictTitle(facts.verdict)),
                secondary: TemplateInsightNarrator.overallSentence(facts),
                size: EvolutionSummaryConstants.headlineSize
            )
        }
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.vertical, 16)
        .frame(width: 390)
        .background(BrandColors.background)
        .environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        #expect(image.size.width == 390)
        if let output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
            try data.write(to: output.appending(path: "evolution-summary-\(name).png"))
        }
    }

    @Test func summaryCard() throws {
        try Self.render("dark", scheme: .dark)
        try Self.render("light", scheme: .light)
    }

    @Test func sentenceIsSecondPersonAndCitesWhatGotWorse() {
        var facts = Self.overall.facts
        facts.worsenedNote = EvolutionText.worsenedNote(overall: Self.overall, outlook: TodaySummary.empty.race)
        let sentence = TemplateInsightNarrator.overallSentence(facts)
            .replacingOccurrences(of: "\u{2060}", with: "").replacingOccurrences(of: "\u{00A0}", with: " ")
        #expect(sentence == "Você melhorou em 4 de 6 indicadores. O pace na Z2 ficou 4 s/km mais lento.")
    }
}
