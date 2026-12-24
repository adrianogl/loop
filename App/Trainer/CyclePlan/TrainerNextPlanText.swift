import Foundation
import Insights
import LoopCore

enum TrainerNextPlanText {
    private typealias P = TrainerCyclePlanText

    static let changeDate = "Mudar data"
    static let startNow = "Começar já"
    static let save = "Salvar data"

    static func title(_ next: TrainerNextPlan) -> String { "Plano novo em \(P.date(next.start))" }

    static func subtitle(_ next: TrainerNextPlan) -> String {
        next.target.cycle.map { "\(P.info($0.focus).name) · \($0.weeks) semanas" } ?? TrainerText.targetTitle(next.target)
    }

    static func until(_ next: TrainerNextPlan) -> String { "Até \(P.date(next.start.adding(days: -1)))" }

    static func keeps(_ plan: TrainerPlan) -> String { "segue o plano \(TrainerPlanReviewText.planName(plan))" }

    static func undo(_ plan: TrainerPlan) -> String { "Desfazer e manter \(TrainerPlanReviewText.planName(plan))" }

    static func startNowConfirmation(_ next: TrainerNextPlan) -> DSConfirmContent {
        DSConfirmContent(
            title: "Começar o plano novo hoje?", subtitle: "O plano atual para hoje e vai para Ciclos anteriores.", confirmTitle: startNow, style: .neutral
        )
    }
}
