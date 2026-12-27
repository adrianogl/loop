import Insights
import LoopCore
import SwiftUI

struct TrainerFocusCard: View {
    @Binding var form: TrainerCycleForm

    private typealias T = TrainerCyclePlanText

    var body: some View {
        let info = T.info(form)
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSFlowLayout(spacing: DSSpacing.s2) {
                ForEach(TrainerCyclePlanConstants.foci, id: \.self) { focus in
                    DSFilterChip(title: T.info(focus).name, isSelected: focus == form.focus) { form.choose(focus) }
                }
            }
            Text(info.description).font(.subheadline).foregroundStyle(BrandColors.dim)
            if form.focus == .performance {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    Text(T.referenceCaption).font(.subheadline).foregroundStyle(BrandColors.text)
                    DSSegmentBar(
                        options: TrainerEngine.cycleRacePaceMeters.map { DSSegmentOption(value: $0, title: T.referenceName($0)) },
                        selection: $form.referenceMeters, neutral: true
                    )
                }
            }
            DSLaneGroup {
                DSLane(title: T.volumeLane, value: info.volume, style: .text)
                DSLane(title: T.qualityLane, value: info.quality, style: .text)
                DSLane(title: T.longLane, value: info.long, style: .text)
            }
        }
    }
}

struct TrainerCycleLengthCard: View {
    @Binding var form: TrainerCycleForm
    let minimumWeeks: Int

    private typealias T = TrainerCyclePlanText

    var body: some View {
        let settings = form.settings(peakMeters: 0)
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSegmentBar(
                options: TrainerEngine.cycleLengths.map { DSSegmentOption(value: $0, title: T.weeksOption($0), isEnabled: $0 >= minimumWeeks) },
                selection: $form.weeks, neutral: true
            )
            if let first = TrainerEngine.cycleLengths.first, first < minimumWeeks {
                Text(T.tooShort(week: minimumWeeks, weeks: TrainerEngine.cycleLengths.last { $0 < minimumWeeks } ?? first))
                    .font(.caption).foregroundStyle(BrandColors.dim)
            }
            TrainerPhaseShareBar(phases: TrainerEngine.cyclePhaseWeeks(settings).map { (T.phaseName($0.phase, focus: form.focus), $0.weeks) })
            DSLaneGroup { DSLaneToggle(title: T.continuousToggle, isOn: $form.continuous) }
            Text(T.ending(settings)).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct TrainerPhaseShareBar: View {
    let phases: [(name: String, weeks: Int)]

    var body: some View {
        let total = CGFloat(max(phases.map(\.weeks).reduce(0, +), 1))
        let gaps = TrainerConstants.phaseGap * CGFloat(max(phases.count - 1, 0))
        GeometryReader { proxy in
            HStack(alignment: .top, spacing: TrainerConstants.phaseGap) {
                ForEach(Array(phases.enumerated()), id: \.offset) { _, phase in
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        DSProgressBar(value: 1, color: BrandColors.text, height: TrainerConstants.phaseBarHeight)
                        Text(phase.name)
                        Text(TrainerCyclePlanText.weeksOption(phase.weeks))
                    }
                    .font(.caption2)
                    .foregroundStyle(BrandColors.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(TrainerConstants.phaseNameScale)
                    .frame(width: max((proxy.size.width - gaps) * CGFloat(phase.weeks) / total, 0), alignment: .leading)
                }
            }
        }
        .frame(height: TrainerCyclePlanConstants.phaseShareHeight)
        .accessibilityElement(children: .combine)
    }
}

struct TrainerStartCard: View {
    @Binding var choice: TrainerStartChoice
    @Binding var date: Date
    let start: Day
    let today: Day
    let cycleWeeks: Int?
    let startsAfterTarget: Bool

    private typealias T = TrainerCyclePlanText

    var body: some View {
        let monday = TrainerStartDates.nextMonday(from: start)
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSegmentBar(options: TrainerCyclePlanConstants.startOptions, selection: $choice, neutral: true)
            if choice == .date || cycleWeeks != nil {
                DSLaneGroup {
                    if choice == .date {
                        DSLaneDate(title: T.startDate, selection: $date, bounds: TrainerStartDates.bounds(from: today))
                            .environment(\.locale, TrainerConstants.locale)
                    }
                    if cycleWeeks != nil {
                        DSLane(title: T.firstWeek, value: T.range(monday, monday.adding(days: TrainerConstants.weekdayCount - 1)))
                    }
                }
            }
            Text(cycleWeeks.map { T.startNote(start: start, firstWeek: monday, weeks: $0) } ?? T.startNote(start))
                .font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            if startsAfterTarget { TrainerWarningLine(text: T.raceBeforeStart) }
        }
    }
}

struct TrainerProgressionLanes: View {
    @Binding var form: TrainerCycleForm
    let peakMeters: Double

    private typealias T = TrainerCyclePlanText
    private typealias C = TrainerCyclePlanConstants

    var body: some View {
        let increase = form.increase(peakMeters: peakMeters)
        let maximum = form.maximum(peakMeters: peakMeters)
        let range = TrainerEngine.cycleMaximumRange(peakMeters: peakMeters)
        DSStepperLane(
            title: T.increase, value: T.kilometers(increase), canDecrement: increase > 0,
            canIncrement: increase < TrainerEngine.cycleIncreaseLimit(peakMeters: peakMeters),
            onDecrement: { form.increaseMeters = max(increase - C.increaseStepMeters, 0) },
            onIncrement: { form.increaseMeters = increase + C.increaseStepMeters }
        )
        DSStepperLane(
            title: T.maximum, detail: T.maximumDetail, value: T.kilometers(maximum), canDecrement: maximum > range.lowerBound,
            canIncrement: maximum < range.upperBound,
            onDecrement: { form.maximumPeakMeters = max(maximum - C.maximumStepMeters, range.lowerBound) },
            onIncrement: { form.maximumPeakMeters = min(maximum + C.maximumStepMeters, range.upperBound) }
        )
    }
}

struct TrainerProgressionPeaks: View {
    let form: TrainerCycleForm
    let startMeters: Double
    let peakMeters: Double
    let structure: [Int: TrainerDayKind]
    let paces: TrainerPaces
    let target: TrainerTarget

    private typealias T = TrainerCyclePlanText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(T.peaks(TrainerEngine.cyclePeaks(
                settings: form.settings(peakMeters: peakMeters), startMeters: startMeters, peakMeters: peakMeters, structure: structure, paces: paces, target: target
            )))
                .font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            Text(T.progressionHint).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct TrainerFocusSummary: View {
    let focus: TrainerFocus
    let weeks: Int

    private typealias T = TrainerCyclePlanText

    var body: some View {
        if let fit = T.fit(focus, weeks: weeks) {
            let tone: DSStateTone = T.isBestFit(focus, weeks: weeks) ? .good : .attention
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                Text(T.title(focus: focus, weeks: weeks)).font(.headline).foregroundStyle(BrandColors.text)
                Text(tone.marked(T.fitLine(focus, weeks: weeks))).font(.subheadline.weight(.semibold)).foregroundStyle(tone.color)
                Text(fit.summary).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                TrainerGainCost(focus: focus)
                Text(fit.caution).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct TrainerGainCost: View {
    let focus: TrainerFocus

    private typealias T = TrainerCyclePlanText

    var body: some View {
        let info = T.info(focus)
        HStack(alignment: .top, spacing: DSSpacing.s4) {
            column(T.gain, info.gain)
            column(T.cost, info.cost)
        }
    }

    private func column(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(BrandColors.dim)
            Text(text).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
