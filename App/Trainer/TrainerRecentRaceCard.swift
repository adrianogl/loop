import Insights
import SwiftUI

struct TrainerRecentRaceCard: View {
    @Binding var overrides: [TrainerPaceKind: Double]
    @State private var meters = TrainerRecentRaceConstants.distances[0].meters
    @State private var minutes = TrainerRecentRaceConstants.defaultMinutes
    @State private var seconds = 0

    private typealias C = TrainerRecentRaceConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSAnswerHeadline(primary: C.title + C.period, secondary: C.text, level: .subpage)
            DSSegmentBar(options: C.distanceOptions, selection: $meters, neutral: true)
            DSLaneGroup {
                DSStepperLane(
                    title: C.minutesLabel, value: String(format: C.timeFormat, minutes, seconds),
                    canDecrement: minutes > C.minuteRange.lowerBound, canIncrement: minutes < C.minuteRange.upperBound,
                    onDecrement: { minutes -= 1 }, onIncrement: { minutes += 1 }
                )
                DSStepperLane(
                    title: C.secondsLabel, value: "\(seconds)",
                    canDecrement: seconds >= C.secondsStep, canIncrement: seconds + C.secondsStep <= C.secondsMax,
                    onDecrement: { seconds -= C.secondsStep }, onIncrement: { seconds += C.secondsStep }
                )
            }
            Button(overrides.isEmpty ? C.apply : C.applied) {
                overrides = TrainerEngine.pacesFromRecentRace(meters: meters, seconds: Double(minutes * 60 + seconds))
            }
            .buttonStyle(.ds(.text))
        }
    }
}
