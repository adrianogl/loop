import Foundation
import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct TrainerDifficultyTextTests {
    private let day = Day(year: 2026, month: 11, day: 16)

    private func workout(_ kind: TrainerDayKind, meters: Double, offset: Int = 0) -> TrainerWorkout {
        TrainerWorkout(day: day.adding(days: offset), kind: kind, title: "", totalMeters: meters, steps: [], rationale: "")
    }

    private func planned(z2: Double, z3: Double, score: Int?) -> TrainerWorkoutDifficulty {
        TrainerWorkoutDifficulty(planned: TrainerLoad(zoneMinutes: [0, z2, z3, 0, 0]), plannedScore: score)
    }

    @Test func plannedShowsTheBandAndTheZoneMinutes() {
        var difficulty = planned(z2: 82.2, z3: 26.8, score: 6)
        difficulty.lighter = TrainerDifficultyComparison(workout: workout(.long, meters: 14_000, offset: 1), score: 4)
        difficulty.heavier = TrainerDifficultyComparison(workout: workout(.threshold, meters: 9_000, offset: 2), score: 7)
        #expect(TrainerDifficultyText.plannedCaption(6) == "/10 · moderado")
        #expect(TrainerDifficultyText.plannedContext(difficulty) == "82 min em Z2 e 27 min em Z3. Mais pesado que o longão de 14 km (4/10), mais leve que o limiar de 9 km (7/10).")
    }

    @Test func plannedWithOnlyOneComparison() {
        var difficulty = planned(z2: 40, z3: 0, score: 3)
        difficulty.heavier = TrainerDifficultyComparison(workout: workout(.easy, meters: 10_000), score: 4)
        #expect(TrainerDifficultyText.plannedContext(difficulty) == "40 min em Z2. Mais leve que a rodagem de 10 km (4/10).")
    }

    @Test func shortHistoryExplainsWhenTheScoreShowsUp() {
        #expect(TrainerDifficultyText.plannedContext(planned(z2: 50, z3: 0, score: nil)) == "50 min em Z2. A nota aparece depois de 10 corridas com FC.")
    }

    @Test func bandsHaveNames() {
        #expect([2, 5, 8, 10].map(TrainerDifficultyText.bandName) == ["leve", "moderado", "forte", "muito forte"])
    }

    @Test func doneShowsTheCostAndTheReason() {
        var difficulty = planned(z2: 82, z3: 27, score: 6)
        difficulty.ran = true
        difficulty.done = TrainerLoad(zoneMinutes: [0, 70, 41, 0, 0])
        difficulty.doneScore = 8
        difficulty.reason = TrainerDifficultyReason(zone: 3, doneMinutes: 41, plannedMinutes: 27)
        #expect(TrainerDifficultyText.doneCaption(difficulty) == "/10 · forte · previsto 6")
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: nil) == "A FC subiu para Z3: 41 min em Z3 contra 27 previstos.")
        let muggy = RunWeather(temperature: 29.2, dewPoint: 21)
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: muggy) == "A FC subiu para Z3: 41 min em Z3 contra 27 previstos. Calor de 29 °C, dia abafado.")
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: RunWeather(temperature: 29, dewPoint: 12)) == "A FC subiu para Z3: 41 min em Z3 contra 27 previstos.")
    }

    @Test func doneBelowThePlan() {
        let reason = TrainerDifficultyReason(zone: 4, doneMinutes: 12, plannedMinutes: 24)
        #expect(TrainerDifficultyText.reason(reason) == "A FC ficou abaixo do previsto: 12 min em Z4 contra 24 previstos.")
    }

    @Test func doneWithoutHeartRateShowsOnlyThePlan() {
        var difficulty = planned(z2: 50, z3: 0, score: 5)
        difficulty.ran = true
        #expect(TrainerDifficultyText.doneCaption(difficulty) == "/10 · moderado · sem FC")
        #expect(TrainerDifficultyText.doneContext(difficulty, weather: nil) == nil)
    }

    @Test func weekComparesWithTheAverageAndNamesTheStrongDays() {
        let days = [
            TrainerWeekDifficultyDay(day: day, state: .done, kind: .easy, score: 3, plannedScore: 3, isToday: false),
            TrainerWeekDifficultyDay(day: day.adding(days: 1), state: .done, kind: .threshold, score: 7, plannedScore: 7, isToday: false),
            TrainerWeekDifficultyDay(day: day.adding(days: 3), state: .done, kind: .vo2max, score: 7, plannedScore: 6, isToday: false),
            TrainerWeekDifficultyDay(day: day.adding(days: 5), state: .done, kind: .long, score: 8, plannedScore: 6, isToday: true),
            TrainerWeekDifficultyDay(day: day.adding(days: 6), state: .upcoming, kind: .easy, score: 2, plannedScore: 2, isToday: false),
        ]
        let week = TrainerWeekDifficulty(score: 7, plannedScore: 6, average: 5, days: days)
        #expect(TrainerDifficultyText.weekCaption(week) == "forte · prevista 6")
        #expect(TrainerDifficultyText.weekSentence(week) == "Mais pesada que a sua média das últimas 8 semanas (5/10). Três dias fortes: limiar, VO2 e longão. O longão custou mais que o previsto.")
    }

    @Test func weekWithoutDoneDaysShowsOnlyTheBand() {
        let days = [TrainerWeekDifficultyDay(day: day, state: .upcoming, kind: .easy, score: 3, plannedScore: 3, isToday: false)]
        let week = TrainerWeekDifficulty(score: 4, plannedScore: 4, average: 4, days: days)
        #expect(TrainerDifficultyText.weekCaption(week) == "moderado")
        #expect(TrainerDifficultyText.weekSentence(week) == "No nível da sua média das últimas 8 semanas (4/10).")
    }

    @Test func weekWithoutScore() {
        let week = TrainerWeekDifficulty(score: nil, plannedScore: nil, average: nil, days: [])
        #expect(TrainerDifficultyText.weekCaption(week) == nil)
        #expect(TrainerDifficultyText.weekSentence(week) == "A nota aparece depois de 10 corridas com FC.")
    }
}
