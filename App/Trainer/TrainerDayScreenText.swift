import Foundation
import Insights

enum TrainerDayScreenText {
    private typealias C = TrainerDayScreenConstants

    static let plannedTab = "Planejado"
    static let doneTab = "Feito"
    static let runSeparator = " · "
    static let labelSeparator = " · "
    static let stepsTitle = "Etapas"
    static let doneMark = "✓"

    static func headline(_ workout: TrainerWorkout) -> String {
        workout.title + C.period
    }

    static func difficulty(_ difficulty: TrainerWorkoutDifficulty) -> String {
        String(format: C.difficultyFormat, TrainerDifficultyText.pillTitle(difficulty.plannedIntensity), difficulty.plannedScore)
    }

    static func warning(_ text: String) -> String {
        C.warningMark + text
    }

    static func week(_ index: Int) -> String {
        String(format: C.weekFormat, index)
    }

    static func strength(_ title: String) -> String {
        C.strengthPrefix + title
    }

    static func source(_ model: StrengthDayCardModel) -> String {
        model.isClaude ? ClaudeText.source : TrainerStrengthText.chipName(model.source)
    }

    static func run(_ run: TrainerRun) -> String? {
        let parts = TrainerRunStats.items(run).dropFirst().prefix(C.runItems).map { $0.1 }
        return parts.isEmpty ? nil : parts.joined(separator: runSeparator)
    }
}
