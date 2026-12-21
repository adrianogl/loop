import Foundation
import Insights
import WorkoutAnalysis

enum TrainerGoalText {
    private typealias C = TrainerGoalConstants

    static let thresholdCaption = "limiar hoje → que a meta pede"
    static let goal = "Meta"
    static let week = "Semana"
    static let phase = "Fase"
    static let zones = "Zonas e ritmos"
    static let change = "Mudar prova ou meta"

    static func thresholds(current: Double, needed: Double) -> String {
        WorkoutFormat.clock(current) + C.arrow + WorkoutFormat.clock(needed)
    }

    static func sentence(plan: TrainerPlan, needed: Double) -> String {
        var parts = [TrainerText.thresholdGap(current: plan.paces.threshold, needed: needed)]
        if let entry = TrainerEngine.goalPaceThreshold(target: plan.target), !TrainerEngine.goalPaceOpen(target: plan.target, paces: plan.paces) {
            parts.append(TrainerText.goalPaceEntry(entry))
        }
        return parts.joined(separator: C.joiner)
    }
}
