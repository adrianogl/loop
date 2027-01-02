import Testing
import Metrics
@testable import loop

@Suite struct TodayAnswerTextTests {
    @Test func pendingRunPairsTheDistanceWithTheReadiness() {
        let input = TodayAnswerInput(today: TodayAnswerWorkout(name: "Longão", kilometers: 20), verdict: .moderate)
        #expect(TodayAnswerText.answer(input) == TodayAnswer(primary: "Longão hoje, 20 km.", secondary: "Pede treino moderado.", tellsReadiness: true))
    }

    @Test func nameWithDistanceDoesNotRepeatTheKilometers() {
        let input = TodayAnswerInput(today: TodayAnswerWorkout(name: "Limiar 9 km", kilometers: 9), verdict: .hard)
        #expect(TodayAnswerText.answer(input).primary == "Limiar 9 km hoje.")
        #expect(TodayAnswerText.answer(input).secondary == "Pode treinar forte.")
    }

    @Test func readinessStageDrivesTheSecondPart() {
        let today = TodayAnswerWorkout(name: "Rodagem", kilometers: 10.5)
        #expect(TodayAnswerText.answer(TodayAnswerInput(today: today, stage: .waiting)).secondary == TodayAnswerText.waiting)
        #expect(TodayAnswerText.answer(TodayAnswerInput(today: today, stage: .missingNight)).secondary == TodayAnswerText.missingNight)
        #expect(TodayAnswerText.answer(TodayAnswerInput(today: today, stage: .preview, verdict: .rest)).secondary == "Prévia: deve dar descanso.")
        #expect(TodayAnswerText.answer(TodayAnswerInput(today: today, stage: .preview)).secondary == nil)
        #expect(TodayAnswerText.answer(TodayAnswerInput(today: today, verdict: .rest)).primary == "Rodagem hoje, 10,5 km.")
    }

    @Test func withoutVerdictTheCardStillTellsTheReadiness() {
        let input = TodayAnswerInput(today: TodayAnswerWorkout(name: "Rodagem", kilometers: 10), stage: .unavailable)
        #expect(TodayAnswerText.answer(input).tellsReadiness == false)
    }

    @Test func doneRunPointsToTomorrow() {
        let input = TodayAnswerInput(
            today: TodayAnswerWorkout(name: "Rodagem", kilometers: 12), todayDone: true, tomorrow: TodayAnswerWorkout(name: "Limiar", kilometers: 13)
        )
        #expect(TodayAnswerText.answer(input) == TodayAnswer(primary: "Rodagem feita.", secondary: "Amanhã, limiar de 13 km."))
    }

    @Test func doneRunAgreesWithTheWorkoutName() {
        #expect(TodayAnswerText.doneLine(TodayAnswerWorkout(name: "Prova")) == "Prova feita.")
        #expect(TodayAnswerText.doneLine(TodayAnswerWorkout(name: "Longão")) == "Longão feito.")
        #expect(TodayAnswerText.doneLine(TodayAnswerWorkout(name: "VO2 máx")) == "VO2 máx feito.")
        #expect(TodayAnswerText.doneLine(TodayAnswerWorkout(name: TodayAnswerText.runFallback)) == "Treino feito.")
    }

    @Test func restDayDescribesTomorrow() {
        #expect(TodayAnswerText.answer(TodayAnswerInput()) == TodayAnswer(primary: "Folga hoje.", secondary: "Nada planejado para amanhã."))
        #expect(TodayAnswerText.answer(TodayAnswerInput(tomorrowStrength: true)).secondary == "Amanhã, força.")
        let both = TodayAnswerInput(tomorrow: TodayAnswerWorkout(name: "Rodagem", kilometers: 10), tomorrowStrength: true)
        #expect(TodayAnswerText.answer(both).secondary == "Amanhã, rodagem e força.")
        let acronym = TodayAnswerInput(tomorrow: TodayAnswerWorkout(name: "VO2 máx", kilometers: 9.6))
        #expect(TodayAnswerText.answer(acronym).secondary == "Amanhã, VO2 máx de 9,6 km.")
    }

    @Test func liveStrengthWinsOverThePlan() {
        let input = TodayAnswerInput(today: TodayAnswerWorkout(name: "Rodagem", kilometers: 10), liveStrength: "Treino B · inferiores")
        #expect(TodayAnswerText.answer(input) == TodayAnswer(primary: "Força agora.", secondary: "Treino B · inferiores."))
        #expect(TodayAnswerText.answer(TodayAnswerInput(liveStrength: "")).secondary == nil)
    }

    @Test func withoutPlanShowsTheLastRun() {
        #expect(TodayAnswerText.answer(TodayAnswerInput(hasPlan: false, daysSinceLastRun: 0)) == TodayAnswer(primary: "Sem plano de corrida.", secondary: "Último treino hoje."))
        #expect(TodayAnswerText.answer(TodayAnswerInput(hasPlan: false, daysSinceLastRun: 1)).secondary == "Último treino ontem.")
        #expect(TodayAnswerText.answer(TodayAnswerInput(hasPlan: false, daysSinceLastRun: 4)).secondary == "Último treino há 4 dias.")
        #expect(TodayAnswerText.answer(TodayAnswerInput(hasPlan: false)).secondary == nil)
    }
}
