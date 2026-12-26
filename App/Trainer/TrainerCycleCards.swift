import Insights
import SwiftUI

struct TrainerCycleSuggestionCard: View {
    let review: TrainerCycleReview
    let ended: Bool
    let onSuggestion: () -> Void
    let onOther: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            Text(TrainerCycleText.verdictTitle(review.verdict)).font(.headline).foregroundStyle(BrandColors.text)
            VStack(alignment: .leading, spacing: 0) {
                volume(CyclePageConstants.nextPeakTitle, from: review.currentPeakMeters, to: review.suggestedPeakMeters)
                Rectangle().fill(BrandColors.line).frame(height: 1)
                volume(CyclePageConstants.nextStartTitle, from: review.currentStartMeters, to: review.suggestedStartMeters)
                Text(CyclePageConstants.nextCaption).font(.caption).foregroundStyle(BrandColors.dim)
            }
            if !review.reasons.isEmpty {
                Text(review.reasons.prefix(TrainerCycleConstants.maximumReasons).map(TrainerCycleText.reason).joined(separator: " "))
                    .font(.footnote)
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(ended ? TrainerCycleText.createWithSuggestion : TrainerCycleText.applySuggestion, action: onSuggestion)
                .buttonStyle(.ds(.primary))
            Button(TrainerCycleText.chooseOther, action: onOther)
                .buttonStyle(.ds(.text))
                .frame(maxWidth: .infinity)
        }
        .brandCard()
    }

    private func volume(_ title: String, from current: Double, to next: Double) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
            Spacer(minLength: DSSpacing.s2)
            Text(TrainerCycleText.nextVolume(from: current, to: next)).fontWeight(.semibold).monospacedDigit()
        }
        .font(.callout)
        .foregroundStyle(BrandColors.text)
        .padding(.vertical, DSSpacing.s3)
        .accessibilityElement(children: .combine)
    }
}

struct TrainerCycleVolumeSection: View {
    let review: TrainerCycleReview

    var body: some View {
        let below = review.weeks.filter { TrainerCycleConstants.isBelow(done: $0.doneMeters, total: $0.plannedMeters) }
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(TrainerCycleText.volumeHeading(review))
            TrainerCycleChart(weeks: review.weeks)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(TrainerCycleText.chartLabel(review))
            if !below.isEmpty {
                Text(TrainerCycleText.belowLine(below.map(\.index)))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandColors.attentionText)
            }
        }
        .padding(.top, DSLaneConstants.groupTop)
    }
}

struct TrainerCycleChart: View {
    let weeks: [TrainerCycleWeek]

    var body: some View {
        let height = TrainerCycleConstants.chartHeight
        let top = max(weeks.map(\.plannedMeters).max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: TrainerCycleConstants.barSpacing) {
            ForEach(weeks, id: \.index) { week in
                let shape = RoundedRectangle(cornerRadius: TrainerCycleConstants.barRadius)
                ZStack(alignment: .bottom) {
                    shape.fill(BrandColors.track).frame(height: height * week.plannedMeters / top)
                    shape
                        .fill(TrainerCycleConstants.shareColor(done: week.doneMeters, total: week.plannedMeters))
                        .frame(height: height * min(week.doneMeters / top, 1))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: height, alignment: .bottom)
    }
}

struct TrainerCycleKeySection: View {
    let review: TrainerCycleReview

    private var rows: [(String, TrainerCycleCount)] {
        [
            (review.longestLongMeters.map(TrainerCycleText.keyLongWithLongest) ?? TrainerCycleText.keyLong, review.long),
            (TrainerCycleText.keyThreshold, review.threshold),
            (TrainerCycleText.keyVo2, review.vo2),
            (TrainerCycleText.keyMediumLong, review.mediumLong),
        ]
        .filter { $0.1.total > 0 }
    }

    var body: some View {
        DSLaneGroup(title: TrainerCycleText.keyTitle) {
            ForEach(rows, id: \.0) { title, count in
                let below = TrainerCycleConstants.isBelow(done: Double(count.done), total: Double(count.total))
                DSLane(
                    title: title, detail: TrainerCycleText.count(count),
                    value: (below ? TrainerCycleText.warnedMark : "") + "\(count.done)",
                    color: below ? BrandColors.attentionText : BrandColors.text
                )
            }
        }
    }
}

struct TrainerCycleBodySection: View {
    let review: TrainerCycleReview

    var body: some View {
        DSLaneGroup(title: TrainerCycleText.bodyTitle) {
            if let first = review.readinessFirst, let last = review.readinessLast {
                DSLane(title: TrainerCycleText.readinessTitle, detail: TrainerCycleText.readinessCaption(first), value: TrainerCycleText.readiness(last))
                DSLane(
                    title: TrainerCycleText.lowReadinessTitle,
                    detail: TrainerCycleText.lowReadinessCaption(TrainerEngine.cycleLowReadiness),
                    value: String(review.lowReadinessDays)
                )
            } else {
                DSLane(title: TrainerCycleText.noReadiness, dimmed: true)
            }
            DSLane(title: TrainerCycleText.lightWeeksTitle, detail: TrainerCycleText.lightWeeksCaption, value: String(review.extraLightWeeks.count))
            DSLane(
                title: TrainerCycleText.longsMissedTitle, detail: TrainerCycleText.longsMissedCaption(review.long.total),
                value: String(review.longsMissed)
            )
        }
    }
}

struct TrainerCycleFormSection: View {
    let predictions: [TrainerCycleChange]

    var body: some View {
        DSLaneGroup(title: TrainerCycleText.formTitle) {
            ForEach(Array(predictions.enumerated()), id: \.offset) { _, change in
                DSLane(title: TrainerCycleText.formLine(change)) {
                    Text(TrainerCycleText.formDelta(change))
                        .font(BrandFonts.number(DSLaneConstants.valueSize))
                        .foregroundStyle(deltaColor(change))
                }
            }
        }
    }

    private func deltaColor(_ change: TrainerCycleChange) -> Color {
        let delta = (change.last - change.first).rounded()
        if delta < 0 { return BrandColors.accent }
        if delta > 0 { return BrandColors.attentionText }
        return BrandColors.dim
    }
}
