import Foundation
import Insights
import LoopCore

enum TrainerDayScreenText {
    private typealias C = TrainerDayScreenConstants

    static let plannedTab = "Planejado"
    static let doneTab = "Feito"
    static let runSeparator = " · "
    static let labelSeparator = " · "
    static let stepsTitle = "Etapas"
    static let doneMark = "✓"

    static let changeButton = "Mudar este treino"
    static let changeHint = "trocar de dia, reorganizar a semana ou ajustar"

    static func headline(_ workout: TrainerWorkout, today: Day) -> String {
        let suffix = switch workout.day {
        case today: C.todaySuffix
        case today.adding(days: 1): C.tomorrowSuffix
        default: ""
        }
        return TrainerText.displayTitle(workout) + suffix + C.period
    }

    static func numbers(_ workout: TrainerWorkout, estimate: RunTimeRange?) -> [DSStatItem] {
        var items = [DSStatItem(value: TrainerText.distance(workout.totalMeters), caption: C.distanceLabel)]
        if let estimate { items.append(time(estimate)) }
        if let main = TrainerText.mainNumber(workout) {
            items.append(main)
        } else if let pace = TrainerText.paceRange(low: workout.paceLow, high: workout.paceHigh) {
            items.append(DSStatItem(value: pace.replacingOccurrences(of: TrainerStageConstants.paceUnit, with: ""), caption: C.paceLabel))
        }
        return items
    }

    private static func time(_ estimate: RunTimeRange) -> DSStatItem {
        let low = Int((estimate.fastest / C.secondsPerMinute).rounded(.down))
        let high = max(Int((estimate.slowest / C.secondsPerMinute).rounded(.up)), low)
        guard high < C.minutesLimit else { return DSStatItem(value: RunTimeText.range(estimate), caption: C.timeLabel) }
        let text = low == high ? "\(low)" : "\(low)\(RunTimeConstants.separator)\(high)"
        return DSStatItem(value: estimate.approximate ? RunTimeConstants.approximatePrefix + text : text, caption: C.minutesLabel)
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
