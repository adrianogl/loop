import CoreGraphics
import Insights
import SwiftUI

enum TrainerCyclePlanConstants {
    static let startOptions: [DSSegmentOption<TrainerStartChoice>] = [
        DSSegmentOption(value: .today, title: "Hoje"),
        DSSegmentOption(value: .monday, title: "Segunda"),
        DSSegmentOption(value: .date, title: "Data"),
    ]
    static let foci: [TrainerFocus] = [.performance, .volume, .endurance, .speed, .maintenance, .comeback]
    static let progressiveFoci: Set<TrainerFocus> = [.performance, .volume, .endurance]
    static let defaultReferenceMeters = 10_000.0
    static let marathonMeters = 42_195.0
    static let comebackRuns = 5
    static let increaseStepMeters = 1_000.0
    static let maximumStepMeters = 5_000.0
    static let barsHeight: CGFloat = 96
    static let cycleBarsHeight: CGFloat = 110
    static let barSpacing: CGFloat = 3
    static let cycleBarSpacing: CGFloat = 1
    static let cycleGap: CGFloat = 8
    static let barRadius: CGFloat = 2
    static let lightOpacity = 0.4
    static let forecastOpacity = 0.35
    static let phaseShareHeight: CGFloat = 42
    static let weekColumn: CGFloat = 46
    static let statColumns = 2
    static let datePickerWeeks = TrainerEngine.cycleStartWeeksAhead
}
