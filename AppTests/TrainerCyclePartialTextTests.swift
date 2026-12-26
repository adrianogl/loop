import Foundation
import Insights
import LoopCore
import Testing
@testable import loop

@Suite struct TrainerCyclePartialTextTests {
    private typealias F = TrainerCyclePartialFixtures
    private typealias T = TrainerCyclePartialText

    @Test func eachConclusionHasItsOwnText() {
        #expect(T.headline(F.onTrack) == "no caminho")
        #expect(T.headline(F.adjust) == "vale ajustar")
        #expect(T.headline(F.changeFocus) == "vale trocar de foco")
        #expect(T.footer(F.onTrack) == "Nada muda no plano. A próxima parcial é na semana 8.")
        #expect(T.footer(F.adjust) == "Se aplicar, vale a partir da semana 9.")
        #expect(T.footer(F.changeFocus) == "Se trocar, vale a partir da semana 9.")
        #expect(T.footer(F.applied)?.contains("76 km, a partir de") == true)
        #expect(T.keep(.peak(from: 85_000, to: 76_000)) == "Manter 85 km")
    }

    @Test func lanesSayTheDirectionInWords() {
        let lanes = Dictionary(uniqueKeysWithValues: T.lanes(F.onTrack).map { ($0.title, $0) })
        #expect(lanes["Volume do bloco"]?.value == "96%")
        #expect(lanes["Limiar e VO2 no alvo"]?.value == "7 de 8")
        #expect(lanes["FC no limiar"]?.note?.hasSuffix("2 bpm a menos") == true)
        #expect(lanes["FC no limiar"]?.tone == .good)
        #expect(lanes["Previsão de 10 km"]?.note?.hasSuffix("12 s a menos") == true)
        #expect(lanes["Prontidão média"]?.note == "= estável")
        #expect(T.lanes(F.changeFocus).first { $0.title == "Previsão de 5 km" }?.note == "= igual à S4")
    }

    @Test func theEmailKeepsTheSectionLimit() {
        let four = (1...4).map { WeeklyReviewSection(title: "T\($0)", text: "Texto \($0).") }
        let result = T.sections(four, partial: F.adjust)

        #expect(result.map(\.title) == ["T1", "T2", "Como está o ciclo", "T4"])
        #expect(result[2].text.contains("Texto 3."))
        #expect(result[2].text.contains("85 → 76 km"))
        #expect(result[2].text.count <= 1_200)
        #expect(T.sections(Array(four.prefix(2)), partial: F.onTrack).map(\.title) == ["T1", "Como está o ciclo", "T2"])
        #expect(T.sections(four, partial: nil) == four)
    }

    @Test func theFormKeepsTheEmphasisUntilTheFocusChanges() {
        var form = TrainerCycleForm(settings: TrainerCycleSettings(
            focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 95_000,
            emphasis: .vo2, emphasisCause: .leastProgress
        ))
        #expect(form.settings(peakMeters: 85_000).emphasis == .vo2)
        form.choose(.endurance)
        #expect(form.settings(peakMeters: 85_000).emphasis == nil)
        #expect(form.weeks == 12)
        form.choose(.speed)
        #expect(form.weeks == 8)
        #expect(!form.isProgressive)
    }

    @Test func everyFocusHasTexts() {
        for focus in TrainerFocus.allCases {
            #expect(TrainerCyclePlanConstants.foci.contains(focus))
            for weeks in TrainerEngine.cycleLengths { #expect(TrainerCyclePlanText.fit(focus, weeks: weeks) != nil) }
        }
    }
}
