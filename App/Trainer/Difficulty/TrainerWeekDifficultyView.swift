import Insights
import SwiftUI

struct TrainerWeekLoadLine: View {
    let week: TrainerWeekDifficulty

    var body: some View {
        let score = Text("\(week.score)").fontWeight(.semibold)
        Text("\(TrainerDifficultyConstants.loadLabel) \(score) \(TrainerDifficultyText.weekLoadTail(week))")
            .font(.footnote)
            .foregroundStyle(BrandColors.text)
            .monospacedDigit()
    }
}

struct TrainerWeekDifficultyChart: View {
    let week: TrainerWeekDifficulty

    var body: some View {
        let C = TrainerDifficultyConstants.self
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            HStack(alignment: .bottom, spacing: C.weekBarSpacing) {
                ForEach(week.days) { day in
                    VStack(spacing: DSSpacing.s1 + 2) {
                        bar(day)
                        Text(TrainerDifficultyText.dayLabel(day))
                            .font(.caption2.weight(day.isToday ? .semibold : .regular))
                            .foregroundStyle(day.isToday ? BrandColors.accent : BrandColors.dim)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, C.todayRingGap + C.todayLineWidth)
            .frame(height: C.weekChartHeight + C.labelHeight + DSSpacing.s1 + 2, alignment: .bottom)
            .accessibilityHidden(true)
            let sentence = TrainerDifficultyText.weekSentence(week)
            if !sentence.isEmpty {
                Text(sentence).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func bar(_ day: TrainerWeekDifficultyDay) -> some View {
        let C = TrainerDifficultyConstants.self
        let shape = RoundedRectangle(cornerRadius: C.weekBarRadius, style: .continuous)
        if let score = day.score, let intensity = day.intensity, day.state == .done || day.state == .upcoming {
            let height = max(C.minimumBarHeight, C.weekChartHeight * CGFloat(Double(score) / C.maxScore))
            Group {
                if day.state == .done {
                    TrainerIntensityFill(intensity: intensity, shape: shape)
                } else {
                    shape.strokeBorder(TrainerDifficultyStyle.fill(intensity), style: StrokeStyle(lineWidth: C.dashedLineWidth, dash: C.dashPattern))
                }
            }
            .frame(height: height)
            .overlay {
                if day.isToday {
                    RoundedRectangle(cornerRadius: C.weekBarRadius + C.todayRingGap + C.todayLineWidth, style: .continuous)
                        .strokeBorder(BrandColors.accent, lineWidth: C.todayLineWidth)
                        .padding(-(C.todayRingGap + C.todayLineWidth))
                }
            }
        } else {
            RoundedRectangle(cornerRadius: C.restBarRadius, style: .continuous)
                .fill(BrandColors.line)
                .frame(height: C.restBarHeight)
        }
    }
}
