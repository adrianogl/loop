import Foundation
import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct TrainerDifficultyTextTests {
    private let day = Day(year: 2026, month: 12, day: 14)

    private func workout(_ kind: TrainerDayKind, meters: Double, offset: Int = 0) -> TrainerWorkout {
        TrainerWorkout(day: day.adding(days: offset), kind: kind, title: "", totalMeters: meters, steps: [], rationale: "")
    }

    private func planned(_ minutes: [Double]) -> TrainerWorkoutDifficulty {
        let load = TrainerLoad(zoneMinutes: minutes)
        return TrainerWorkoutDifficulty(planned: load, plannedScore: TrainerDifficulty.workoutScore(load.value))
    }

    @Test func longEasyRunExplainsTheLoadAndTheReferences() {
        var difficulty = planned([0, 100, 0, 0, 0])
        difficulty.longestOfWeek = true
        difficulty.lighter = TrainerDifficultyComparison(workout: workout(.easy, meters: 10_000, offset: 1), score: 3)
        difficulty.heavier = TrainerDifficultyComparison(workout: workout(.threshold, meters: 11_000, offset: 2), score: 7)
        #expect(difficulty.plannedScore == 6)
        #expect(TrainerDifficultyText.plannedLoadCaption(difficulty.plannedIntensity) == "carga leve")
        #expect(TrainerDifficultyText.plannedContext(difficulty) == "Quase tudo em Z2, mas são 1h40: o treino mais longo da semana. Uma rodagem de 10 km tem carga 3; um limiar de 11 km, 7.")
    }

    @Test func loadIsExplainedOnlyWhenItSeemsToContradictTheIntensity() {
        #expect(TrainerDifficultyText.loadExplanation(planned([8, 15, 0, 0, 8]), isHills: true) == TrainerLoadExplanation(
            reason: "8 min fortes em um treino de cerca de 31 min. Por isso a carga é baixa.",
            note: "A carga conta só tempo e zona. O esforço das pernas na subida e na descida fica de fora."
        ))
        #expect(TrainerDifficultyText.loadExplanation(planned([0, 104, 0, 0, 0]), isHills: false)?.reason == "Quase tudo em Z2, mas são cerca de 1h44. A carga é alta pelo tempo, não pelo ritmo.")
        #expect(TrainerDifficultyText.loadExplanation(planned([0, 55, 0, 0, 0]), isHills: false) == nil)
        #expect(TrainerDifficultyText.loadExplanation(planned([3, 18, 0, 27, 0]), isHills: false) == nil)
    }

    @Test func shortEasyRunAndASingleReference() {
        var difficulty = planned([5, 45, 0, 0, 0])
        difficulty.heavier = TrainerDifficultyComparison(workout: workout(.long, meters: 18_000), score: 5)
        #expect(TrainerDifficultyText.plannedContext(difficulty) == "Quase tudo em Z2: 50 min. Um longão de 18 km tem carga 5.")
    }

    @Test func hardAndModerateShowTheShareAboveTheZone() {
        #expect(TrainerDifficultyText.intensityReason(planned([3, 18, 0, 27, 0])) == "27 min em Z4 ou acima, 56% do tempo.")
        #expect(TrainerDifficultyText.intensityReason(planned([0, 60, 27, 0, 0])) == "27 min em Z3 ou acima, 31% do tempo.")
    }

    @Test func doneShowsThePlannedIntensityAndTheLoad() {
        var difficulty = planned([0, 100, 8, 0, 0])
        difficulty.ran = true
        difficulty.done = TrainerLoad(zoneMinutes: [0, 70, 34, 0, 0])
        difficulty.doneScore = 7
        difficulty.reason = TrainerDifficultyReason(zone: 3, doneMinutes: 34, plannedMinutes: 8)
        #expect(TrainerDifficultyText.doneRows(difficulty).map(\.label) == ["feita", "prevista"])
        #expect(TrainerDifficultyText.doneRows(difficulty).map(\.detail) == ["7 · moderado", "6 · leve"])
        #expect(TrainerDifficultyText.doneRows(difficulty).map(\.spoken) == ["feita: 7 de 10, moderado", "prevista: 6 de 10, leve"])
        #expect(TrainerDifficultyText.doneNote(difficulty) == nil)
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: nil) == "Mais forte que o previsto: 34 min em Z3 contra 8 previstos.")
        let muggy = RunWeather(temperature: 29.2, dewPoint: 21)
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: muggy) == "Mais forte que o previsto: 34 min em Z3 contra 8 previstos. Calor de 29 °C, dia abafado.")
    }

    @Test func reasonWithoutPlannedMinutesInTheZone() {
        var difficulty = planned([0, 100, 0, 0, 0])
        difficulty.done = TrainerLoad(zoneMinutes: [0, 66, 34, 0, 0])
        difficulty.doneScore = 7
        let reason = TrainerDifficultyReason(zone: 3, doneMinutes: 34, plannedMinutes: 0)
        #expect(TrainerDifficultyText.reason(reason, difficulty: difficulty) == "Mais forte que o previsto: 34 min em Z3, nenhum previsto.")
    }

    @Test func sameIntensityWithMoreLoad() {
        var difficulty = planned([0, 50, 0, 0, 0])
        difficulty.ran = true
        difficulty.done = TrainerLoad(zoneMinutes: [5, 90, 0, 0, 0])
        difficulty.doneScore = 5
        difficulty.reason = TrainerDifficultyReason(zone: 2, doneMinutes: 90, plannedMinutes: 50)
        #expect(TrainerDifficultyText.doneRows(difficulty).map(\.detail) == ["5 · leve", "3 · leve"])
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: nil) == "Custou mais que o previsto: 90 min em Z2 contra 50 previstos.")
    }

    @Test func doneWithoutHeartRateShowsOnlyThePlan() {
        var difficulty = planned([0, 50, 0, 0, 0])
        difficulty.ran = true
        #expect(TrainerDifficultyText.doneRows(difficulty).map(\.detail) == ["3 · leve"])
        #expect(TrainerDifficultyText.doneRows(difficulty).map(\.isDone) == [false])
        #expect(TrainerDifficultyText.doneNote(difficulty) == "sem FC")
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: nil) == nil)
    }

    @Test func weekGroupsTheDaysByIntensity() {
        let entries: [(TrainerWeekDayState, TrainerDayKind, Int, TrainerIntensity)] = [
            (.done, .easy, 3, .light), (.done, .threshold, 5, .hard), (.done, .easy, 3, .light), (.done, .vo2max, 5, .hard),
            (.done, .easy, 3, .light), (.upcoming, .long, 6, .light),
        ]
        let days = entries.enumerated().map { offset, entry in
            TrainerWeekDifficultyDay(day: day.adding(days: offset), state: entry.0, kind: entry.1, score: entry.2, intensity: entry.3, isToday: offset == 5)
        }
        let week = TrainerWeekDifficulty(score: 6, plannedScore: 6, average: 6, days: days)
        #expect(TrainerDifficultyText.weekPlanned(week) == "previsto 6")
        #expect(TrainerDifficultyText.weekLoadTail(week) == "de 10 · previsto 6")
        #expect(days.map(TrainerDifficultyText.dayLabel) == ["seg L", "ter F", "qua L", "qui F", "sex L", "sáb L"])
        #expect(TrainerDifficultyText.weekSentence(week) == "Dois dias fortes (limiar e VO2), três leves e o longão leve de sábado. Carga igual à média das últimas 8 semanas.")
    }

    @Test func weekComparesWithTheAverageOnlyWhenThereIsOne() {
        let days = [
            TrainerWeekDifficultyDay(day: day, state: .done, kind: .threshold, score: 4, intensity: .moderate, isToday: false),
            TrainerWeekDifficultyDay(day: day.adding(days: 1), state: .missed, kind: .easy, score: nil, intensity: nil, isToday: false),
        ]
        #expect(TrainerDifficultyText.weekSentence(TrainerWeekDifficulty(score: 7, plannedScore: 6, average: 5, days: days))
            == "Um dia moderado (limiar). Carga acima da média das últimas 8 semanas (5).")
        #expect(TrainerDifficultyText.weekSentence(TrainerWeekDifficulty(score: 3, plannedScore: 6, average: nil, days: days)) == "Um dia moderado (limiar).")
        #expect(days.map(TrainerDifficultyText.dayLabel) == ["seg M", "ter"])
        #expect(TrainerDifficultyText.weekSentence(TrainerWeekDifficulty(score: 3, plannedScore: 6, average: 5, days: days))
            == "Um dia moderado (limiar). Carga abaixo da média das últimas 8 semanas (5).")
    }
}
