import Foundation
import Insights
import LoopCore

struct TrainerCycleForm: Equatable {
    var focus = TrainerFocus.performance
    var referenceMeters = TrainerCyclePlanConstants.defaultReferenceMeters
    var weeks = TrainerEngine.defaultCycleWeeks(.performance)
    var continuous = true
    var increaseMeters: Double?
    var maximumPeakMeters: Double?
    var emphasis: TrainerEmphasis?
    var emphasisCause: TrainerEmphasisCause?
    var name: String?
    var text: String?

    init() {}

    init(settings: TrainerCycleSettings) {
        focus = settings.focus
        referenceMeters = settings.referenceMeters ?? TrainerCyclePlanConstants.defaultReferenceMeters
        weeks = settings.weeks
        continuous = settings.continuous
        increaseMeters = settings.increaseMeters
        maximumPeakMeters = settings.maximumPeakMeters
        emphasis = settings.emphasis
        emphasisCause = settings.emphasisCause
    }

    init(target: TrainerTarget, plan: TrainerPlan, today: Day) {
        if let settings = target.cycle {
            self.init(settings: settings)
            if target.name != TrainerCyclePlanText.info(settings.focus).name { name = target.name }
        } else {
            self.init()
            name = target.name
            if let date = target.date, today <= date {
                let left = today.days(until: date) / TrainerConstants.weekdayCount + 1
                weeks = TrainerEngine.cycleLengths.min { abs($0 - left) < abs($1 - left) } ?? weeks
                continuous = false
            }
        }
        text = target.text
    }

    var isMarathon: Bool { focus == .performance && referenceMeters == TrainerCyclePlanConstants.marathonMeters }

    var isProgressive: Bool { continuous && TrainerCyclePlanConstants.progressiveFoci.contains(focus) }

    mutating func choose(_ next: TrainerFocus) {
        guard next != focus else { return }
        focus = next
        weeks = TrainerEngine.defaultCycleWeeks(next)
        name = nil
        emphasis = nil
        emphasisCause = nil
    }

    func increase(peakMeters: Double) -> Double {
        min(increaseMeters ?? TrainerEngine.defaultCycleProgression(peakMeters: peakMeters).increaseMeters, TrainerEngine.cycleIncreaseLimit(peakMeters: peakMeters))
    }

    func maximum(peakMeters: Double) -> Double {
        max(maximumPeakMeters ?? TrainerEngine.defaultCycleProgression(peakMeters: peakMeters).maximumPeakMeters, peakMeters)
    }

    func settings(peakMeters: Double) -> TrainerCycleSettings {
        TrainerCycleSettings(
            focus: focus, referenceMeters: focus == .performance ? referenceMeters : nil, weeks: weeks, continuous: continuous,
            increaseMeters: increase(peakMeters: peakMeters), maximumPeakMeters: maximum(peakMeters: peakMeters), emphasis: emphasis, emphasisCause: emphasisCause
        )
    }

    func target(peakMeters: Double) -> TrainerTarget {
        TrainerTarget(
            kind: .text, name: name ?? TrainerCyclePlanText.info(focus).name, text: text, cycle: settings(peakMeters: peakMeters)
        )
    }
}
