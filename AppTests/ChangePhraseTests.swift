import Insights
import Testing
@testable import trAIning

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

    @Test func tallyAgreesInNumber() {
        #expect(EvolutionText.tallyWords(.better, count: 1) == "melhorou")
        #expect(EvolutionText.tallyWords(.better, count: 2) == "melhoraram")
        #expect(EvolutionText.tallyWords(.worse, count: 1) == "piorou")
        #expect(EvolutionText.tallyWords(.same, count: 3) == "estáveis")
    }
}
