import Foundation
import Insights
import LoopCore
import SwiftUI

enum TrainerDayScreenText {
    private typealias C = TrainerDayScreenConstants

    static let plannedTab = "Planejado"
    static let doneTab = "Feito"
    static let runSeparator = " · "
    static let labelSeparator = " · "
    static let stepsTitle = "Etapas"
    static let purposeTitle = "Para que serve"
    static let formatTitle = "Por que neste formato"
    static let paceTitle = "De onde vem o ritmo"
    static let doneMark = "✓"

    static let changeButton = "Mudar este treino"
    static let changeHint = "trocar de dia, reorganizar a semana ou ajustar"

    static func headline(_ workout: TrainerWorkout, today: Day) -> String {
        sentence(TrainerText.displayTitle(workout), day: workout.day, today: today)
    }

    static func sentence(_ title: String, day: Day?, today: Day) -> String {
        let suffix = switch day {
        case today: C.todaySuffix
        case today.adding(days: 1): C.tomorrowSuffix
        default: ""
        }
        return title + suffix + C.period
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
        DSStatItem(value: RunTimeText.range(estimate), caption: C.timeLabel)
    }

    static func context(_ parts: [String], edited: String?) -> Text? {
        guard !parts.isEmpty || edited != nil else { return nil }
        let base = Text(parts.joined(separator: labelSeparator)).foregroundStyle(BrandColors.dim)
        guard let edited else { return base }
        return base + Text(parts.isEmpty ? "" : labelSeparator).foregroundStyle(BrandColors.dim) + Text(edited).foregroundStyle(BrandColors.attentionText)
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
