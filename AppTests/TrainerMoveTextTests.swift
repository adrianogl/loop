import Foundation
import Insights
import Testing
import TrainingCore
@testable import trAIning

@Suite struct TrainerMoveTextTests {
    private let monday = Day(year: 2026, month: 11, day: 30)
    private var wednesday: Day { monday.adding(days: 2) }
    private var thursday: Day { monday.adding(days: 3) }
    private var friday: Day { monday.adding(days: 4) }
    private var sunday: Day { monday.adding(days: 6) }
    private var move: TrainerWorkoutMove { TrainerWorkoutMove(from: wednesday, to: sunday, kind: .easy) }

    private func workout(_ day: Day, _ kind: TrainerDayKind, edited: Bool = false) -> TrainerWorkout {
        TrainerWorkout(
            day: day, kind: kind, title: kind == .off ? "Folga" : "Rodagem 9 km", totalMeters: kind == .off ? 0 : 9_000, steps: [],
            paceLow: 290, paceHigh: 304, rationale: "", edited: edited
        )
    }

    @Test func dayCardAsksByPastOrFutureDay() {
        #expect(TrainerAdjustText.moveQuestion(wednesday, today: thursday) == "Não deu para correr?")
        #expect(TrainerAdjustText.moveQuestion(friday, today: thursday) == "Não vai dar na sexta?")
        #expect(TrainerAdjustText.moveButton == "Fazer em outro dia")
        #expect(TrainerAdjustText.chip(.postponeWorkout) == "Adiar treino")
    }

    @Test func proposalTextsMatchTheMock() {
        #expect(TrainerAdjustText.moveTargetsLabel(workout(wednesday, .easy)) == "Rodagem 9 km de quarta vai para")
        #expect(TrainerAdjustText.moveTargetChip(TrainerMoveTarget(day: sunday, kind: .off, title: "Folga", available: true)) == "Dom 6 · folga")
        #expect(TrainerAdjustText.moveSummary(workout(wednesday, .easy), to: sunday, freesDay: true, keepsStrength: true)
            == "Rodagem de quarta passa para domingo. A força de quarta fica onde está.")
        #expect(TrainerAdjustText.undoMoveSummary(move) == "O treino volta de domingo para quarta, como no plano.")
    }

    @Test func weekRowsMarkTheOriginAndTheMovedWorkout() {
        let origin = TrainerText.dayLine(workout(wednesday, .off, edited: true), postponed: .movedFrom(move))
        #expect(origin.title == "Folga")
        #expect(origin.detail == "Adiado para domingo")

        let moved = TrainerText.dayLine(workout(sunday, .easy, edited: true), postponed: .movedTo(move))
        #expect(moved.tags.contains(TrainerDayTag(text: "adiado", style: .attention)))
        #expect(!moved.tags.contains { $0.text == TrainerText.editedStatus })
    }

    @Test func proposalRowsIncludeThePastOrigin() {
        let plan = TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: [:], paces: TrainerPaces(easy: 300, long: 290, threshold: 260, vo2max: 240),
            weeks: [], workouts: [workout(wednesday, .easy), workout(thursday, .easy), workout(sunday, .off)], versions: []
        )
        let after = TrainerEngine.moveWorkout(plan, from: wednesday, to: sunday, now: .now)

        let proposal = TrainerAdjustRouter.proposal(
            action: .moveWorkout(from: wednesday, to: sunday), before: plan, after: after, today: thursday, fallback: "", rowsFrom: wednesday
        )

        #expect(proposal.rows.map(\.day) == [wednesday, sunday])
        #expect(proposal.rows.first?.after.title == "Folga")
    }
}
