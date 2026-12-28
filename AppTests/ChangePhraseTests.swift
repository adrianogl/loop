import Insights
import Narrative
import Testing
@testable import loop

private func plain(_ text: String?) -> String? {
    text?.replacingOccurrences(of: "\u{2060}", with: "").replacingOccurrences(of: "\u{00A0}", with: " ")
}

@Suite struct ChangePhraseTests {
    @Test func paceSaysFasterOrSlowerWithoutSign() {
        #expect(plain(EvolutionText.changePhrase(-9, .pace)) == "9 s/km mais rápido")
        #expect(plain(EvolutionText.changePhrase(6, .pace)) == "6 s/km mais lento")
        #expect(plain(EvolutionText.changePhrase(-65, .pace)) == "1:05/km mais rápido")
        #expect(plain(EvolutionText.changePhrase(0.3, .pace)) == EvolutionConstants.noChange)
    }

    @Test func predictionUsesFeminine() {
        #expect(plain(EvolutionText.changePhrase(-80, .duration, feminine: true)) == "1:20 mais rápida")
        #expect(plain(EvolutionText.changePhrase(21, .duration, feminine: true)) == "21 s mais lenta")
    }

    @Test func numberSaysMoreOrLess() {
        #expect(plain(EvolutionText.changePhrase(0.8, .number(decimals: 1, unit: ""))) == "0,8 a mais")
        #expect(plain(EvolutionText.changePhrase(-8, .number(decimals: 0, unit: " km"))) == "8 km a menos")
        #expect(plain(EvolutionText.changePhrase(0.04, .number(decimals: 1, unit: ""))) == EvolutionConstants.noChange)
    }

    @Test func goalGapSaysAboveOrBelow() {
        #expect(plain(EvolutionText.goalGapPhrase(100)) == "1:40 acima da meta")
        #expect(plain(EvolutionText.goalGapPhrase(-45)) == "45 s abaixo da meta")
        #expect(plain(EvolutionText.goalGapPhrase(0.2)) == "na meta")
        #expect(RacesText.goalGapText(prediction: 5_500, goal: 5_400) == "1:40 acima da meta")
        #expect(RacesText.gapPhrase(3_600, minus: 3_630, target: RacesConstants.eveTarget, equal: RacesConstants.onEve) == "30 s abaixo da previsão da véspera")
    }

    @Test func stableIndicatorShowsItsMargin() {
        #expect(plain(EvolutionText.marginText(.thresholdPace)) == "3 s/km")
        #expect(plain(EvolutionText.marginText(.vo2max)) == "0,5")
        #expect(plain(EvolutionText.marginText(.fitness)) == "2")
        #expect(plain(EvolutionText.marginText(.monthlyVolume)) == "10%")
        #expect(plain(EvolutionText.marginText(.racePrediction)) == "0,5%")
        let stable = Indicator(kind: .thresholdPace, today: 253, delta: -2, goalGap: nil, trend: .same)
        #expect(plain(EvolutionText.indicatorChange(stable, format: .pace)) == "2 s/km mais rápido, dentro da margem de 3 s/km")
        let worse = Indicator(kind: .zone2Pace, today: 312, delta: 6, goalGap: nil, trend: .worse)
        #expect(plain(EvolutionText.indicatorChange(worse, format: .pace)) == "6 s/km mais lento")
    }

    @Test func worsenedNoteCitesWhatGotWorse() {
        let facts = OverallFacts(verdict: .better, improved: 4, worsened: 2, total: 6, goalGapSeconds: nil)
        let indicators = [
            Indicator(kind: .vo2max, today: 57.4, delta: 0.7, goalGap: nil, trend: .better),
            Indicator(kind: .zone2Pace, today: 300, delta: 4, goalGap: nil, trend: .worse),
            Indicator(kind: .monthlyVolume, today: 150, delta: -30, goalGap: nil, trend: .worse),
        ]
        let note = EvolutionText.worsenedNote(overall: OverallState(indicators: indicators, facts: facts), outlook: TodaySummary.empty.race)
        #expect(plain(note) == "O pace na Z2 ficou 4 s/km mais lento e o volume mensal caiu 30 km.")
        let none = OverallState(indicators: [indicators[0]], facts: facts)
        #expect(EvolutionText.worsenedNote(overall: none, outlook: TodaySummary.empty.race) == nil)
    }

    @Test func indicatorBlockSaysTheChangeInWords() {
        let stable = Indicator(kind: .thresholdPace, today: 249, delta: -1, goalGap: nil, trend: .same)
        #expect(EvolutionText.indicatorChangeText(stable, format: .pace) == "estável")
        #expect(plain(EvolutionText.indicatorChangeText(Indicator(kind: .thresholdPace, today: 249, delta: -3, goalGap: nil, trend: .better), format: .pace)) == "3 s/km mais rápido")
        #expect(plain(EvolutionText.indicatorChangeText(Indicator(kind: .vo2max, today: 57, delta: 0.5, goalGap: nil, trend: .better), format: .number(decimals: 1, unit: ""))) == "0,5 a mais")
        #expect(plain(EvolutionText.indicatorChangeText(Indicator(kind: .fitness, today: 119, delta: -14, goalGap: nil, trend: .worse), format: .number(decimals: 0, unit: ""))) == "14 a menos")
        #expect(EvolutionText.indicatorChangeText(Indicator(kind: .fitness, today: 119, delta: nil, goalGap: nil, trend: .unknown), format: .number(decimals: 0, unit: "")) == nil)
    }
}
