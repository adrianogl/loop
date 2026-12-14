import Testing
@testable import Insights

@Suite struct WeeklyReviewTests {
    private func days() -> [WeeklyReviewDay] {
        [
            WeeklyReviewDay(weekday: "segunda", noun: "a rodagem", kind: .easy, plannedKm: 12, doneKm: 12.3, status: .done, score: 95),
            WeeklyReviewDay(weekday: "terça", noun: "o limiar", kind: .quality, plannedKm: 9, doneKm: 9, status: .done, score: 88),
            WeeklyReviewDay(weekday: "quinta", noun: "o VO2", kind: .quality, plannedKm: 9, doneKm: 9.4, status: .done, score: 86),
            WeeklyReviewDay(
                weekday: "sábado", noun: "o longão", kind: .long, plannedKm: 20, doneKm: 15.8, status: .partial, score: 81,
                heat: WeeklyReviewHeat(temperature: 25.2, dewPoint: 20.6, seconds: 7)
            ),
            WeeklyReviewDay(weekday: "domingo", noun: nil, kind: nil, plannedKm: nil, doneKm: nil, status: .off),
        ]
    }

    private func input(
        days: [WeeklyReviewDay]? = nil, doneKm: Double = 66.6, runs: Int = 6, strength: WeeklyReviewCount? = WeeklyReviewCount(done: 1, planned: 5),
        recovery: WeeklyReviewRecovery = WeeklyReviewRecovery(), next: WeeklyReviewNext = WeeklyReviewNext(index: 3, reason: nil, plannedKm: nil)
    ) -> WeeklyReviewInput {
        WeeklyReviewInput(
            doneKm: doneKm, plannedKm: 68, runs: runs, plannedRuns: 6, days: days ?? self.days(), strength: strength, recovery: recovery, next: next
        )
    }

    @Test func wellListsVolumeQualityAndBestScore() {
        let well = WeeklyReview.well(input())
        #expect(well == [
            "Corrida quase completa: 66,6 de 68 km e as 6 corridas feitas.",
            "O limiar de terça e o VO2 de quinta ficaram no alvo.",
            "A rodagem de segunda teve a melhor nota da semana (95).",
        ])
    }

    @Test func qualityDayWithBlocksOffTargetIsNotListedAsOnTarget() {
        var list = days()
        list[1] = WeeklyReviewDay(weekday: "terça", noun: "o limiar", kind: .quality, plannedKm: 9, doneKm: 9, status: .done, score: 70, offTarget: true)
        let well = WeeklyReview.well(input(days: list))
        #expect(well.contains("O VO2 de quinta ficou no alvo."))
        #expect(!well.contains { $0.contains("limiar") })
    }

    @Test func wellWithoutDataIsEmpty() {
        let empty = WeeklyReviewInput(
            doneKm: 0, plannedKm: nil, runs: 0, plannedRuns: nil, days: [], strength: nil, recovery: WeeklyReviewRecovery(),
            next: WeeklyReviewNext(index: nil, reason: nil, plannedKm: nil)
        )
        #expect(WeeklyReview.well(empty).isEmpty)
        #expect(WeeklyReview.short(empty) == ["Nenhuma corrida na semana."])
        #expect(WeeklyReview.recovery(empty.recovery).isEmpty)
        #expect(WeeklyReview.changes(empty).isEmpty)
        #expect(WeeklyReview.sections(empty).map(\.title) == ["O que não fechou"])
    }

    @Test func wellCountsCompleteLongAndStrength() {
        var list = days()
        list[3] = WeeklyReviewDay(weekday: "sábado", noun: "o longão", kind: .long, plannedKm: 20, doneKm: 20.1, status: .done)
        let well = WeeklyReview.well(input(days: list, doneKm: 70.9, strength: WeeklyReviewCount(done: 5, planned: 5)))
        #expect(well.first == "Volume completo: 70,9 de 68 km e as 6 corridas feitas.")
        #expect(well.contains("O longão de 20 km fechou."))
        #expect(well.last == "Força completa: 5 de 5 sessões.")
    }

    @Test func shortListsStoppedLongHeatAndStrength() {
        #expect(WeeklyReview.short(input()) == [
            "O longão parou no km 15,8.",
            "O calor de sábado (25 °C, orvalho 21 °C) custou cerca de 7 s/km.",
            "Na força, 4 das 5 sessões ficaram de fora.",
        ])
    }

    @Test func shortListsMissedAndPartialDays() {
        let list = [
            WeeklyReviewDay(weekday: "terça", noun: "o limiar", kind: .quality, plannedKm: 9, doneKm: nil, status: .missed),
            WeeklyReviewDay(weekday: "quarta", noun: "a rodagem", kind: .easy, plannedKm: 10, doneKm: 6.2, status: .partial),
            WeeklyReviewDay(weekday: "sábado", noun: "o longão", kind: .long, plannedKm: 20, doneKm: nil, status: .missed),
        ]
        let short = WeeklyReview.short(input(days: list, doneKm: 30, strength: WeeklyReviewCount(done: 2, planned: 3)))
        #expect(short == [
            "Faltaram o limiar de terça e o longão de sábado.",
            "A rodagem de quarta ficou em 6,2 de 10 km.",
            "Na força, 1 das 3 sessões ficou de fora.",
        ])
    }

    @Test func shortMentionsVolumeOnlyWithoutMissedDays() {
        let list = [WeeklyReviewDay(weekday: "quarta", noun: "a rodagem", kind: .easy, plannedKm: 10, doneKm: 6, status: .partial)]
        #expect(WeeklyReview.short(input(days: list, doneKm: 50, strength: nil)).last == "Faltaram 18 km do plano.")
    }

    @Test func recoveryJoinsReadinessHrvSleepAndLoad() {
        let recovery = WeeklyReviewRecovery(
            readiness: [70, 74, 72], hrv: [60, 64], hrvRange: 55...70, sleepSeconds: [24_600, 24_600, 0], load: 530, previousLoad: 500, acuteChronic: 1.1
        )
        #expect(WeeklyReview.recovery(recovery) == [
            "Prontidão média 72, HRV dentro da faixa e sono de 6h50 em média.",
            "A carga aguda subiu 6% sobre a semana anterior, dentro do limite.",
        ])
    }

    @Test func recoveryOmitsMissingData() {
        #expect(WeeklyReview.recovery(WeeklyReviewRecovery(hrv: [50])).isEmpty)
        #expect(WeeklyReview.recovery(WeeklyReviewRecovery(hrv: [50], hrvRange: 55...70)) == ["HRV abaixo da faixa."])
        #expect(WeeklyReview.recovery(WeeklyReviewRecovery(load: 400, previousLoad: 500)) == ["A carga aguda caiu 20% sobre a semana anterior."])
        #expect(WeeklyReview.recovery(WeeklyReviewRecovery(load: 505, previousLoad: 500)) == ["A carga aguda ficou estável em relação à semana anterior."])
        #expect(WeeklyReview.recovery(WeeklyReviewRecovery(acuteChronic: 1.1)) == ["Carga aguda dentro do limite."])
        #expect(WeeklyReview.recovery(WeeklyReviewRecovery(acuteChronic: 1.42)) == ["Carga aguda acima do limite (1,42 da média de 4 semanas)."])
    }

    @Test func singularAgreement() {
        let one = WeeklyReviewInput(
            doneKm: 8, plannedKm: nil, runs: 1, plannedRuns: nil, days: [], strength: WeeklyReviewCount(done: 1, planned: 1),
            recovery: WeeklyReviewRecovery(), next: WeeklyReviewNext(index: nil, reason: nil, plannedKm: nil)
        )
        #expect(WeeklyReview.well(one) == ["8 km em 1 corrida.", "Força completa: 1 de 1 sessão."])
        let planned = WeeklyReviewInput(
            doneKm: 8, plannedKm: 8, runs: 1, plannedRuns: 1, days: [], strength: WeeklyReviewCount(done: 0, planned: 1),
            recovery: WeeklyReviewRecovery(), next: WeeklyReviewNext(index: nil, reason: nil, plannedKm: nil)
        )
        #expect(WeeklyReview.well(planned).first == "Volume completo: 8 de 8 km e a corrida feita.")
        #expect(WeeklyReview.short(planned) == ["Na força, 1 de 1 sessão ficou de fora."])
    }

    @Test func upcomingDaysAreNotMissing() {
        var list = days()
        list.append(WeeklyReviewDay(weekday: "domingo", noun: "o longão", kind: .long, plannedKm: 20, doneKm: nil, status: .upcoming))
        func review(_ done: Double) -> WeeklyReviewInput {
            WeeklyReviewInput(
                doneKm: done, plannedKm: 64, runs: 4, plannedRuns: 5, days: list, strength: nil, recovery: WeeklyReviewRecovery(),
                next: WeeklyReviewNext(index: nil, reason: nil, plannedKm: nil)
            )
        }
        let short = WeeklyReview.short(review(30))
        #expect(!short.joined().contains("domingo"))
        #expect(short.contains("Faltaram 14 km do plano."))
        #expect(WeeklyReview.well(review(40)).first == "Corrida quase completa: 40 de 64 km.")
        #expect(!WeeklyReview.short(review(40)).joined().contains("Faltaram"))
    }

    @Test func changesTitleShowsThePlanLength() {
        let review = input(next: WeeklyReviewNext(index: 3, total: 14, reason: "Motivo.", plannedKm: nil))
        #expect(WeeklyReview.sections(review).last?.title == "O que muda na semana 3 de 14")
    }

    @Test func changesUseReasonVolumeAndLong() {
        let next = WeeklyReviewNext(index: 3, reason: "O longão repete a etapa 1.", plannedKm: 70, longBefore: "Longão 20 km", longAfter: "Longão 22 km")
        #expect(WeeklyReview.changes(input(next: next)) == [
            "O longão repete a etapa 1.", "Volume sobe para 70 km.", "O longão passa de Longão 20 km para Longão 22 km.",
        ])
        let same = WeeklyReviewNext(index: 3, reason: nil, plannedKm: 68.2, longBefore: "Longão 20 km", longAfter: "Longão 20 km")
        #expect(WeeklyReview.changes(input(next: same)) == ["Volume se mantém em 68,2 km."])
        let sections = WeeklyReview.sections(input(next: next))
        #expect(sections.map(\.title) == ["O que foi bem", "O que não fechou", "O que muda na semana 3"])
    }
}
