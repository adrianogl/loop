import Insights
import Testing
@testable import trAIning

@Suite struct EvolutionTabTests {
    @Test func strengthTabOnlyWithMfitConnected() {
        #expect(EvolutionTab.available(strengthConnected: true) == [.summary, .running, .achievements, .strength])
        #expect(EvolutionTab.available(strengthConnected: false) == [.summary, .running, .achievements])
    }

    @Test func restoresStoredTab() {
        #expect(EvolutionTab.resolved("running", strengthConnected: false) == .running)
        #expect(EvolutionTab.resolved("records", strengthConnected: true) == .summary)
        #expect(EvolutionTab.resolved("strength", strengthConnected: true) == .strength)
    }

    @Test func fallsBackToSummaryWhenStoredTabIsUnavailable() {
        #expect(EvolutionTab.resolved("strength", strengthConnected: false) == .summary)
        #expect(EvolutionTab.resolved("", strengthConnected: true) == .summary)
        #expect(EvolutionTab.resolved("desconhecida", strengthConnected: true) == .summary)
    }

    @Test func metricLinkOpensRunningTab() {
        #expect(EvolutionTab.stored("records", opening: [.thresholdPace]) == EvolutionTab.running.rawValue)
        #expect(EvolutionTab.stored("strength", opening: [.prediction5k]) == EvolutionTab.running.rawValue)
    }

    @Test func withoutMetricLinkKeepsStoredTab() {
        #expect(EvolutionTab.stored("records", opening: []) == "records")
    }

    @Test func tabTitlesFollowTheMock() {
        #expect(EvolutionTab.allCases.map(\.title) == ["Resumo", "Corrida", "Conquistas", "Força"])
    }
}
