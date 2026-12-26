import Testing
@testable import Narrative

@Suite struct CoachFeedbackTests {
    private let facts = ["Tiros de 1 km, alvo de 3:40 a 3:50/km.", "Ritmo de cada tiro: 1º 3:45/km, 2º 3:48/km.", "FC média de 150 bpm."]

    private func accepts(_ text: String, facts: [String]? = nil, maxCharacters: Int = 200) -> Bool {
        CoachFeedback.accepts(text, facts: facts ?? self.facts, maxCharacters: maxCharacters)
    }

    @Test func acceptsTextUsingOnlyTheNumbersOfTheFacts() {
        #expect(accepts("Você abriu a 3:45/km e fechou a 3:48/km, com FC média de 150."))
    }

    @Test func rejectsNumbersThatAreNotInTheFacts() {
        #expect(!accepts("Você abriu a 3:44/km."))
        #expect(!accepts("Você abriu a 3:45/km, com FC média de 151."))
        #expect(!accepts("Você abriu a 3:45/km e melhorou 3%."))
    }

    @Test func rejectsPaceRewrittenAsHours() {
        #expect(!accepts("Você abriu em 3 horas e 45 minutos."))
        #expect(!accepts("O tiro durou 1 hora."))
        #expect(accepts("O descanso foi de 1 minuto.", facts: ["Descanso previsto: 1 minuto."]))
    }

    @Test func rejectsHealthClaimsWithoutAFact() {
        #expect(!accepts("A FC de 150 pode indicar dor."))
        #expect(!accepts("Você dormiu mal e a FC foi a 150."))
        #expect(accepts("O calor pode explicar a FC de 150."))
    }

    @Test func rejectsEmptyLongAndFormattedText() {
        #expect(!accepts(""))
        #expect(!accepts("**Bom** ritmo."))
        #expect(!accepts("Bom ritmo.", maxCharacters: 5))
    }

    @Test(arguments: ["Cinco dos oito tiros saíram no alvo.", "Você fez cinco tiros.", "Foram dois quilômetros fortes.", "Três dos 8 tiros caíram.", "Os três últimos tiros caíram.", "Subiu quinze bpm."])
    func rejectsSpelledCounts(text: String) {
        #expect(!accepts(text, facts: ["8 tiros."]))
    }

    @Test(arguments: ["Você começou um pouco forte.", "O primeiro tiro foi o mais lento.", "Foi uma rodagem firme.", "Um dos tiros caiu.", "Todos os tiros saíram no alvo.", "As duas metades foram parecidas."])
    func acceptsWordsThatAreNotCounts(text: String) {
        #expect(accepts(text, facts: ["8 tiros."]))
    }

    @Test func secondIsAUnitOnlyAfterAQuantity() {
        #expect(accepts("O segundo tiro saiu a 3:48/km."))
        #expect(accepts("O segundo quilômetro e a segunda repetição foram firmes."))
        #expect(!accepts("O tiro ficou um segundo mais lento."))
        #expect(accepts("O segundo e o terceiro tiro foram firmes."))
        #expect(accepts("O segundo mais rápido veio no fim."))
        #expect(!accepts("Um segundo separou os tiros."))
        #expect(!accepts("Faltou meio segundo."))
        #expect(!accepts("Foram 45 segundos."))
        #expect(!NarrativeCheck.matches("O segundo tiro foi firme.", template: "Foi firme.", words: []))
    }

    @Test func eachOneOfTheRepeatsIsNotACount() {
        #expect(accepts("Cada um dos 8 tiros ficou no alvo.", facts: ["8 tiros."]))
        #expect(!accepts("Um dos 8 tiros caiu.", facts: ["8 tiros."]))
    }
}
