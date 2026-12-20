import Metrics
import Testing
@testable import loop

@Suite struct ReadinessStageTextTests {
    @Test func previewNamesWhatIsMissing() {
        #expect(ReadinessStageText.previewTitle([.hrv]) == "Falta o HRV")
        #expect(ReadinessStageText.previewTitle([.sleep]) == "Falta o sono")
        #expect(ReadinessStageText.previewTitle([.hrv, .sleep]) == "Faltam o HRV e o sono")
        #expect(ReadinessStageText.previewNote([.hrv]) == "O HRV vale 35% da nota. Ela pode mudar bastante quando ele chegar.")
        #expect(ReadinessStageText.previewNote([.sleep], bodyBatteryMissing: true) == "Sono e Body Battery somam 45% da nota e ainda não chegaram.")
        #expect(ReadinessStageText.previewNote([.sleep]) == "O sono vale 25% da nota. Ela pode mudar quando ele chegar.")
        #expect(ReadinessStageText.previewFoot([.hrv]) == "A nota do dia sai quando o HRV chegar, ou às 10h.")
        #expect(ReadinessStageText.previewFoot([.hrv, .sleep]) == "A nota do dia sai quando o HRV e o sono chegarem, ou às 10h.")
    }

    @Test func finalNoteExplainsTheChangeFromThePreview() {
        #expect(ReadinessStageText.previewChange(from: 86, to: 66, arrived: [.hrv]) == "Era 86 na prévia; o HRV que chegou depois baixou a nota.")
        #expect(ReadinessStageText.previewChange(from: 60, to: 71, arrived: [.sleep]) == "Era 60 na prévia; o sono que chegou depois subiu a nota.")
    }

    @Test func yesterdayLineUsesTheShortVerdict() {
        #expect(ReadinessStageText.yesterdayLine(score: 72, verdict: .hard) == "Ontem: 72, forte")
    }
}
