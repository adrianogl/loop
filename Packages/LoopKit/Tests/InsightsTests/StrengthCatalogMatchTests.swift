import Testing
@testable import Insights

@Suite struct StrengthCatalogMatchTests {
    @Test func everyAliasPointsToACatalogExercise() {
        for alias in StrengthCatalogMatchConstants.aliases {
            #expect(StrengthCatalog.exercise(alias.id) != nil, "\(alias.id)")
        }
    }

    @Test(arguments: [
        ("Supino reto com halteres", "BENCH_PRESS/DUMBBELL_BENCH_PRESS"),
        ("Supino inclinado com barra", "BENCH_PRESS/INCLINE_BARBELL_BENCH_PRESS"),
        ("Remada unilateral com halter", "ROW/SINGLE_ARM_NEUTRAL_GRIP_DUMBBELL_ROW"),
        ("Puxada aberta na polia", "PULL_UP/WIDE_GRIP_LAT_PULLDOWN"),
        ("Tríceps corda", "TRICEPS_EXTENSION/ROPE_PRESSDOWN"),
        ("Elevação lateral com halteres", "LATERAL_RAISE/DUMBBELL_LATERAL_RAISE"),
        ("Mesa flexora", "LEG_CURL/LEG_CURL"),
        ("Prancha", "PLANK/PLANK"),
        ("Afundo com halteres", "LUNGE/DUMBBELL_LUNGE"),
    ])
    func knownNamesFindTheirExercise(name: String, id: String) {
        #expect(StrengthCatalogMatch.exercise(named: name)?.id == id)
    }

    @Test func unknownMachineStaysWithoutName() {
        #expect(StrengthCatalogMatch.exercise(named: "Cadeira abdutora") == nil)
    }

    @Test func strictFallbackNeedsEveryWordAndNoExtraModifier() {
        #expect(StrengthCatalogMatch.exercise(named: "Crucifixo com halteres inclinado")?.id == "FLYE/INCLINE_DUMBBELL_FLYE")
        #expect(StrengthCatalogMatch.exercise(named: "Movimento inventado") == nil)
    }

    @Test func repeatedLookupGivesTheSameExercise() {
        for name in ["Supino reto com halteres", "Cadeira abdutora", "Crucifixo com halteres inclinado", "Rosca martelo na polia"] {
            let first = StrengthCatalogMatch.exercise(named: name)
            #expect(StrengthCatalogMatch.exercise(named: name) == first)
            #expect(StrengthCatalogMatch.match(name) == first)
        }
    }

    @Test(arguments: ["Crucifixo com halteres inclinado", "Agachamento sumo com halter", "Remada alta com barra", "Elevação de quadril unilateral", "Abdominal na bola"])
    func strictMatchesAFullCatalogScan(name: String) {
        let plain = StrengthCatalogMatch.normalized(name)
        let equipment = StrengthCatalogMatch.equipment(in: plain)
        let target = StrengthCatalogMatch.words(plain)
        let scanned = StrengthCatalog.all.filter { candidate in
            let other = StrengthCatalogMatch.normalized(candidate.name)
            let otherWords = StrengthCatalogMatch.words(other)
            return target.isSubset(of: otherWords) && equipment.isSubset(of: StrengthCatalogMatch.equipment(in: other))
                && otherWords.intersection(StrengthCatalogMatchConstants.modifiers).isSubset(of: target)
        }.min { $0.name.count < $1.name.count }
        #expect(StrengthCatalogMatch.strict(plain, equipment: equipment) == scanned)
    }
}
