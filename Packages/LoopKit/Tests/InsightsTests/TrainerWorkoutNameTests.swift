import Testing
import LoopCore
@testable import Insights

@Suite struct TrainerWorkoutNameTests {
    private typealias Case = (kind: TrainerDayKind, method: TrainerMethod?, variant: TrainerVariant?, title: String, withArticle: String, session: String)

    private static let cases: [Case] = [
        (.threshold, .cruiseIntervals, nil, "Limiar", "o limiar", "limiar"),
        (.threshold, .tempo, .continuousTempo, "Tempo", "o treino de tempo", "treino de tempo"),
        (.threshold, .cruiseIntervals, .progressiveThreshold, "Limiar progressivo", "o limiar progressivo", "limiar progressivo"),
        (.threshold, .racePace, .referencePace, "Ritmo específico", "o ritmo específico", "ritmo específico"),
        (.threshold, .racePace, nil, "Ritmo de prova", "o ritmo de prova", "ritmo de prova"),
        (.vo2max, .intervals, nil, "VO2 máx", "o VO2", "VO2"),
        (.vo2max, .intervals, .hills, "Subidas", "as subidas", "treino de subidas"),
        (.vo2max, .repetition, .shortReps, "Tiros curtos", "os tiros curtos", "treino de tiros curtos"),
        (.vo2max, .goalPace, nil, "Pace-alvo", "o pace-alvo", "treino de pace-alvo"),
        (.long, nil, nil, "Longão", "o longão", "longão"),
        (.long, nil, .progressiveLong, "Longão", "o longão", "longão"),
        (.easy, nil, nil, "Rodagem", "a rodagem", "treino de rodagem"),
        (.easy, nil, .strides, "Rodagem", "a rodagem", "treino de rodagem"),
        (.easy, nil, .mediumLong, "Média-longa", "a média-longa", "treino de média-longa"),
        (.easy, nil, .hillSprints, "Rodagem com subidas", "a rodagem com subidas", "treino de rodagem com subidas"),
        (.optionalEasy, nil, nil, "Opcional", "a rodagem opcional", "treino de rodagem opcional"),
        (.optionalEasy, nil, .fartlek, "Fartlek", "o fartlek", "fartlek"),
        (.race, nil, nil, "Prova", "a prova", "prova"),
        (.off, nil, nil, "Folga", "a folga", "folga"),
    ]

    @Test func namesEachWorkoutByMethodAndVariant() {
        for item in Self.cases {
            let name = TrainerWorkoutName(kind: item.kind, method: item.method, variant: item.variant)
            #expect(name.title == item.title)
            #expect(name.withArticle == item.withArticle)
            #expect(name.session == item.session)
        }
    }

    @Test func shortNameIsTheOneInTheWorkoutTitle() {
        for item in Self.cases {
            let name = TrainerWorkoutName(kind: item.kind, method: item.method, variant: item.variant)
            #expect(name.short == TrainerEngineText.titleName(kind: item.kind, method: item.method, variant: item.variant))
            #expect(name.short == (item.kind == .vo2max && name.title == "VO2 máx" ? "VO2" : item.title))
        }
    }

    @Test func sentenceStartKeepsTheAcronymAndAgreesInGenderAndNumber() {
        #expect(TrainerWorkoutName(kind: .vo2max, method: .intervals).sentenceStart == "O VO2")
        #expect(TrainerWorkoutName(kind: .vo2max, variant: .hills).sentenceStart == "As subidas")
        #expect(TrainerWorkoutName(kind: .vo2max, variant: .shortReps).sentenceStart == "Os tiros curtos")
        #expect(TrainerWorkoutName(kind: .easy).sentenceStart == "A rodagem")
    }

    @Test func workoutExposesItsName() {
        let workout = TrainerWorkout(day: Day(year: 2027, month: 1, day: 7), kind: .vo2max, title: "Subidas 6 km", totalMeters: 6_000, steps: [], rationale: "", method: .intervals, variant: .hills)
        #expect(workout.name.title == "Subidas")
    }

    private static let thursday = Day(year: 2027, month: 1, day: 7)
    private static let saturday = Day(year: 2027, month: 1, day: 9)

    private static func workout(_ kind: TrainerDayKind, method: TrainerMethod? = nil, variant: TrainerVariant? = nil, day: Day = thursday) -> TrainerWorkout {
        TrainerWorkout(day: day, kind: kind, title: "", totalMeters: 6_000, steps: [], rationale: "", method: method, variant: variant)
    }

    @Test func readsTheNameFromThePrescribedTitle() {
        #expect(TrainerWorkoutName(title: "Subidas 6 km")?.title == "Subidas")
        #expect(TrainerWorkoutName(title: "Rodagem com subidas 8 km")?.title == "Rodagem com subidas")
        #expect(TrainerWorkoutName(title: "Tiros curtos 8 × 200 m")?.title == "Tiros curtos")
        #expect(TrainerWorkoutName(title: "Limiar progressivo 3 + 2 + 1 km")?.title == "Limiar progressivo")
        #expect(TrainerWorkoutName(title: "Limiar 3 × 2 km")?.title == "Limiar")
        #expect(TrainerWorkoutName(title: "VO2 5 × 1 km")?.title == "VO2 máx")
        #expect(TrainerWorkoutName(title: "Pace-alvo 2 × 3 km")?.title == "Pace-alvo")
        #expect(TrainerWorkoutName(title: "Ritmo específico 8 km")?.title == "Ritmo específico")
        #expect(TrainerWorkoutName(title: "Ritmo de prova 10 km")?.title == "Ritmo de prova")
        #expect(TrainerWorkoutName(title: "Tempo 6 km")?.title == "Tempo")
        #expect(TrainerWorkoutName(title: "Subidas 6,2 km")?.title == "Subidas")
        #expect(TrainerWorkoutName(title: "Rodagem com subidas 8,5 km")?.title == "Rodagem com subidas")
        #expect(TrainerWorkoutName(title: "Tiros curtos 5,6 km")?.title == "Tiros curtos")
        #expect(TrainerWorkoutName(title: "Tempo 7,5 km")?.sentenceStart == "O treino de tempo")
        #expect(TrainerWorkoutName(title: "Tempo 7,5 km")?.label == "tempo")
        #expect(TrainerWorkoutName(title: "Subidas 6,2 km")?.hasPaceTarget == false)
        #expect(TrainerWorkoutName(title: "Tiros curtos 5,6 km")?.hasPaceTarget == true)
        #expect(TrainerWorkoutName(title: "Média-longa 14 km")?.title == "Média-longa")
        #expect(TrainerWorkoutName(title: "Fartlek 8 km")?.title == "Fartlek")
        #expect(TrainerWorkoutName(title: "Opcional 5 km")?.dayTitle == "Rodagem")
        #expect(TrainerWorkoutName(title: "longão 24 km")?.title == "Longão")
        #expect(TrainerWorkoutName(title: "Corrida de rua") == nil)
        #expect(TrainerWorkoutName(title: "Limiares") == nil)
    }

    @Test func articlesFollowGenderAndNumber() {
        #expect(TrainerWorkoutName(kind: .vo2max, variant: .hills).indefinite == "umas subidas")
        #expect(TrainerWorkoutName(kind: .vo2max, variant: .shortReps).indefinite == "uns tiros curtos")
        #expect(TrainerWorkoutName(kind: .threshold).indefinite == "um limiar")
        #expect(TrainerWorkoutName(kind: .easy).indefinite == "uma rodagem")
        #expect(TrainerWorkoutName(kind: .vo2max, variant: .hills).ofName == "das subidas")
        #expect(TrainerWorkoutName(kind: .vo2max, variant: .shortReps).ofName == "dos tiros curtos")
        #expect(TrainerWorkoutName(kind: .vo2max).ofName == "do VO2")
        #expect(TrainerWorkoutName(kind: .easy, variant: .mediumLong).ofName == "da média-longa")
        #expect(TrainerWorkoutName(kind: .vo2max, variant: .hills).agreeing("feito", "feita", "feitos", "feitas") == "feitas")
    }

    @Test func dayNameKeepsRodagemForThePlainOptionalRun() {
        #expect(Self.workout(.optionalEasy).displayName == "Rodagem")
        #expect(Self.workout(.optionalEasy, variant: .fartlek).displayName == "Fartlek")
        #expect(Self.workout(.vo2max, method: .intervals, variant: .hills).displayName == "Subidas")
        #expect(Self.workout(.vo2max, method: .intervals).displayName == "VO2 máx")
    }

    @Test func changeTitleNamesTheWorkoutNotTheKind() {
        #expect(TrainerEngine.changeTitle(Self.workout(.vo2max, method: .intervals, variant: .hills)) == "Subidas de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.vo2max, method: .repetition, variant: .shortReps)) == "Tiros curtos de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.vo2max, method: .goalPace)) == "Pace-alvo de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.vo2max, method: .intervals)) == "VO2 máx de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.threshold, method: .tempo, variant: .continuousTempo)) == "Tempo de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.threshold, variant: .progressiveThreshold)) == "Limiar progressivo de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.threshold, method: .racePace, variant: .referencePace)) == "Ritmo específico de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.threshold, method: .racePace)) == "Ritmo de prova de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.easy, variant: .mediumLong)) == "Média-longa de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.easy, variant: .hillSprints)) == "Rodagem com subidas de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.optionalEasy, variant: .fartlek)) == "Fartlek de quinta, 7")
        #expect(TrainerEngine.changeTitle(Self.workout(.optionalEasy)) == "Rodagem de quinta, 7")
    }

    @Test func missTextsNameTheWorkoutThatMissed() {
        let hills = TrainerQualityMiss(kind: .vo2max, day: Self.thursday, onTarget: 2, total: 5, name: TrainerWorkoutName(kind: .vo2max, variant: .hills))
        #expect(TrainerEngineText.qualityMiss(hills, confirmation: nil).hasPrefix("O treino de subidas de 07/01 ficou fora do alvo em 3 de 5 trechos."))
        let reps = TrainerQualityMiss(
            kind: .vo2max, day: Self.thursday, onTarget: 2, total: 5, name: TrainerWorkoutName(kind: .vo2max, variant: .shortReps),
            earlier: TrainerWorkoutName(kind: .vo2max, variant: .hills)
        )
        #expect(TrainerEngineText.qualityMiss(reps, confirmation: .repeated).hasPrefix("O treino de tiros curtos de 07/01 ficou fora do alvo em 3 de 5 trechos, depois de outro treino de subidas fora do alvo."))
        let plain = TrainerQualityMiss(kind: .vo2max, day: Self.thursday, onTarget: 2, total: 5)
        #expect(TrainerEngineText.qualityMiss(plain, confirmation: .repeated).hasPrefix("O VO2 de 07/01 ficou fora do alvo em 3 de 5 trechos, depois de outro VO2 fora do alvo."))
        let tempo = TrainerQualityMiss(kind: .threshold, day: Self.thursday, onTarget: 0, total: 1, name: TrainerWorkoutName(kind: .threshold, variant: .continuousTempo))
        #expect(TrainerEngineText.qualityMiss(tempo, confirmation: nil).hasPrefix("O treino de tempo de 07/01 ficou fora do alvo"))
        let session = TrainerQualitySession(kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: 5, meters: 1_000)], closing: false)
        #expect(TrainerEngineText.missContext(hills, session: session) == "O último treino de subidas ficou fora do alvo, então este desce uma etapa e ganha 1 min de pausa.")
        #expect(TrainerEngineText.missContext(plain, session: session) == "O último VO2 ficou fora do alvo, então este desce uma etapa e ganha 1 min de pausa.")
    }

    @Test func missNamesDoNotChangeWhichMissesAreEqual() {
        let named = TrainerQualityMiss(kind: .vo2max, day: Self.thursday, onTarget: 2, total: 5, name: TrainerWorkoutName(kind: .vo2max, variant: .hills))
        #expect(named == TrainerQualityMiss(kind: .vo2max, day: Self.thursday, onTarget: 2, total: 5))
    }

    @Test func reclosedTextNamesTheWorkoutAndStillFindsTheSavedReason() {
        let hills = TrainerWorkoutName(kind: .vo2max, variant: .hills)
        #expect(TrainerEngineText.recloseQualityOnTarget(hills, day: Self.thursday, onTarget: 5, total: 5).hasPrefix("O treino de subidas de 07/01 ficou no alvo em 5 de 5 trechos."))
        #expect(TrainerEngineText.savedQualityMissPrefix(.vo2max, day: Self.thursday) == "O vo2 máx de 07/01 ficou fora do alvo")
        #expect(TrainerEngineText.savedQualityMissPrefix(.threshold, day: Self.thursday) == "O limiar de 07/01 ficou fora do alvo")
    }

    @Test func raiseTextNamesBothSessions() {
        let same = TrainerQualityRaise(kind: .threshold, first: Self.thursday, second: Self.saturday)
        #expect(TrainerEngineText.qualityRaised(same) == "O limiar de 07/01 e o de 09/01 ficaram na metade rápida da faixa, sem sinais de cansaço na semana. O próximo fica 3 s/km mais rápido.")
        let mixed = TrainerQualityRaise(
            kind: .vo2max, first: Self.thursday, second: Self.saturday,
            firstName: TrainerWorkoutName(kind: .vo2max, variant: .shortReps), secondName: TrainerWorkoutName(kind: .vo2max)
        )
        #expect(TrainerEngineText.qualityRaised(mixed).hasPrefix("O treino de tiros curtos de 07/01 e o VO2 de 09/01 ficaram na metade rápida da faixa"))
    }

    @Test func warningsAgreeWithThePluralNames() {
        let long = Self.workout(.long, day: Self.saturday.adding(days: -3))
        let hills = Self.workout(.vo2max, method: .intervals, variant: .hills)
        let moved = TrainerEngineText.movedQualityAfterLong(moved: hills, long: long)
        #expect(moved.title == "Subidas logo depois do longão")
        #expect(moved.text.hasPrefix("As subidas na quinta vêm no dia seguinte ao longão"))
        let plain = TrainerEngineText.movedQualityAfterLong(moved: Self.workout(.vo2max, method: .intervals), long: long)
        #expect(plain.title == "VO2 logo depois do longão")
        #expect(plain.text.hasPrefix("O VO2 na quinta vem no dia seguinte ao longão"))
        let reps = Self.workout(.vo2max, method: .repetition, variant: .shortReps)
        #expect(TrainerEngineText.strongLongRest(long: long, quality: reps).contains("e os tiros curtos na quinta vêm logo no dia seguinte"))
        #expect(TrainerEngineText.postponedLongBeforeQuality(long: long, quality: hills).text.contains("as subidas na quinta vêm no dia seguinte"))
        let pair = TrainerEngineText.reorderBackToBack(Self.workout(.threshold, variant: .continuousTempo, day: Self.thursday.adding(days: -1)), hills)
        #expect(pair.text == "Tempo na quarta e subidas na quinta, sem dia leve no meio.")
    }

    @Test func summariesWithTheTitleAgreeWithTheName() {
        let move = TrainerWorkoutMove(from: Self.thursday, to: Self.saturday, kind: .vo2max)
        #expect(TrainerEngineText.movedWorkoutSummary(move, title: "Subidas 6 km") == "Subidas 6 km de qui 07/01 adiadas para sáb 09/01.")
        #expect(TrainerEngineText.movedWorkoutSummary(move, title: "Tiros curtos 6 km") == "Tiros curtos 6 km de qui 07/01 adiados para sáb 09/01.")
        #expect(TrainerEngineText.movedWorkoutSummary(move, title: "VO2 9 km") == "VO2 9 km de qui 07/01 adiado para sáb 09/01.")
        #expect(TrainerEngineText.movedWorkoutSummary(move, title: "Rodagem 8 km") == "Rodagem 8 km de qui 07/01 adiada para sáb 09/01.")
        #expect(TrainerEngineText.undoneMoveSummary(move, title: "Subidas 6 km") == "Subidas 6 km voltaram para qui 07/01.")
        #expect(TrainerEngineText.undoneMoveSummary(move, title: "Limiar 11 km") == "Limiar 11 km voltou para qui 07/01.")
        #expect(TrainerEngineText.travelMoved("Subidas 6 km", from: Self.thursday, to: Self.thursday.adding(days: -1), until: Self.saturday).contains("Subidas 6 km vêm para qua 06/01"))
        #expect(TrainerEngineText.travelMoved("Limiar 11 km", from: Self.thursday, to: Self.thursday.adding(days: -1), until: Self.saturday).contains("Limiar 11 km vem para qua 06/01"))
    }

    @Test func watchLabelFollowsTheWorkoutName() {
        #expect(WatchRun.label(workout: Self.workout(.vo2max, method: .intervals, variant: .hills), title: "") == "SUBIDAS")
        #expect(WatchRun.label(workout: Self.workout(.vo2max, method: .repetition, variant: .shortReps), title: "") == "TIROS CURTOS")
        #expect(WatchRun.label(workout: Self.workout(.threshold, method: .tempo, variant: .continuousTempo), title: "") == "TEMPO")
        #expect(WatchRun.label(workout: Self.workout(.optionalEasy, variant: .fartlek), title: "") == "FARTLEK")
        #expect(WatchRun.label(workout: Self.workout(.easy, variant: .hillSprints), title: "") == "RODAGEM")
        #expect(WatchRun.label(workout: nil, title: "Subidas 6 km") == "SUBIDAS")
        #expect(WatchRun.label(workout: nil, title: "Rodagem com subidas 8 km") == "RODAGEM")
        #expect(WatchRun.label(workout: nil, title: "Tiros curtos 8 × 200 m") == "TIROS CURTOS")
        #expect(WatchRun.label(workout: nil, title: "VO2 5 × 1 km") == "VO2")
        for label in ["SUBIDAS", "TIROS CURTOS", "TEMPO", "FARTLEK"] { #expect(label.count <= WatchRunConstants.labelMaxLength) }
    }
}
