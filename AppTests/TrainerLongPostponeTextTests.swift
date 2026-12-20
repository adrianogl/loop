import Foundation
import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct TrainerLongPostponeTextTests {
    private let saturday = Day(year: 2026, month: 12, day: 5)
    private var postpone: TrainerLongPostpone { TrainerLongPostpone(from: saturday, to: saturday.adding(days: 1)) }

    private func workout(_ day: Day, _ kind: TrainerDayKind, edited: Bool = true) -> TrainerWorkout {
        TrainerWorkout(
            day: day, kind: kind, title: "Longão 20 km", totalMeters: kind == .off ? 0 : 20_000, steps: [], paceLow: 283, paceHigh: 297,
            rationale: "", edited: edited
        )
    }

    @Test func dayCardUsesTheRealDays() {
        #expect(TrainerAdjustText.postponeQuestion(postpone, today: saturday) == "Não dá no sábado?")
        #expect(TrainerAdjustText.postponeQuestion(postpone, today: saturday.adding(days: 1)) == "Não deu para correr?")
        #expect(TrainerAdjustText.postponeButton(postpone) == "Fazer no domingo")
        #expect(TrainerAdjustText.postponeOnlyThisWeek(longDay: 6) == "Só nesta semana. O longão continua no sábado nas próximas.")
        #expect(TrainerAdjustText.postponeOnlyThisWeek(longDay: 5) == "Só nesta semana. O longão continua na sexta nas próximas.")
        #expect(TrainerAdjustText.postponeOnlyThisWeek(longDay: 7) == "Só nesta semana. O longão continua no domingo nas próximas.")
        let friday = TrainerLongPostpone(from: saturday.adding(days: -1), to: saturday)
        #expect(TrainerAdjustText.postponeQuestion(friday, today: saturday.adding(days: -1)) == "Não dá na sexta?")
        #expect(TrainerAdjustText.postponeButton(friday) == "Fazer no sábado")
    }

    @Test func proposalTextsMatchTheMock() {
        #expect(TrainerAdjustText.postponeSummary(postpone, freesDay: true, keepsStrength: true)
            == "O longão de sábado passa para domingo. Sábado fica de folga; a força de sábado fica onde está.")
        #expect(TrainerAdjustText.postponeSummary(postpone, freesDay: true, keepsStrength: false)
            == "O longão de sábado passa para domingo. Sábado fica de folga.")
        #expect(TrainerAdjustText.postponePublishNote(postpone, nextIndex: 4) == "A semana 4 sai depois do longão de domingo ou às 20h de domingo.")
        #expect(TrainerAdjustText.restoreButton(postpone) == "Voltar para sábado")
        #expect(TrainerAdjustText.chip(.postponeLong) == "Adiar longão")
    }

    @Test func weekRowsMarkTheFreedDayAndTheMovedLong() {
        let freed = TrainerText.dayLine(workout(saturday, .off), postponed: .freed(postpone))
        #expect(freed.title == "Folga")
        #expect(freed.detail == "Longão adiado para domingo")

        let moved = TrainerText.dayLine(workout(postpone.to, .long), postponed: .moved(postpone))
        #expect(moved.tags.contains(TrainerDayTag(text: "adiado", style: .attention)))
        #expect(!moved.tags.contains { $0.text == TrainerText.editedStatus })

        let plain = TrainerText.dayLine(workout(postpone.to, .long))
        #expect(plain.tags.contains { $0.text == TrainerText.editedStatus })
    }

    @Test func proposalRowsShowSaturdayAndSundayBeforeAndAfter() {
        let monday = saturday.weekStart
        let plan = TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: [:], paces: TrainerPaces(easy: 320, long: 300, threshold: 260, vo2max: 240),
            weeks: [], workouts: [workout(monday.adding(days: 4), .easy, edited: false), workout(saturday, .long, edited: false), workout(postpone.to, .off, edited: false)],
            versions: []
        )
        let after = TrainerEngine.postponeLong(plan, postpone, now: .now)

        let proposal = TrainerAdjustRouter.proposal(action: .postponeLong(postpone), before: plan, after: after, today: monday, fallback: "")

        #expect(proposal.rows.map(\.label) == ["Sáb 5", "Dom 6"])
        #expect(proposal.rows.map(\.before.title) == ["Longão · 20 km", "Folga"])
        #expect(proposal.rows.map(\.after.title) == ["Folga", "Longão · 20 km"])
        #expect(proposal.scope == TrainerAdjustText.thisWeek)
    }

    @Test func publishNoteHidesOnceTheNextWeekIsPublished() {
        let next = saturday.weekStart.adding(days: 7)

        #expect(TrainerAdjustRouter.postponeNote(postpone, nextIndex: 4, published: saturday.weekStart)
            == "A semana 4 sai depois do longão de domingo ou às 20h de domingo.")
        #expect(TrainerAdjustRouter.postponeNote(postpone, nextIndex: 4, published: nil) != nil)
        #expect(TrainerAdjustRouter.postponeNote(postpone, nextIndex: 4, published: next) == nil)
    }

    @Test func dayChipsStayTogether() {
        #expect(TrainerAdjustConstants.groups[.days] == [.postponeWorkout, .swapDay, .postponeLong, .reorderWeek])
        #expect(Set(TrainerAdjustConstants.groups.values.flatMap { $0 }).count == TrainerAdjustChip.allCases.count)
    }
}
