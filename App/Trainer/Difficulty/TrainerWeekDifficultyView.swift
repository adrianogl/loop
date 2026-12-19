import Insights
import SwiftUI

struct TrainerWeekDifficultyScore: View {
    let week: TrainerWeekDifficulty

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s1) {
                Text("\(week.score)").font(BrandFonts.number(TrainerDifficultyConstants.weekScoreSize)).foregroundStyle(BrandColors.text)
                Text(TrainerDifficultyConstants.weekOutOf).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if let planned = TrainerDifficultyText.weekPlanned(week) {
                Text(planned).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .accessibilityElement(children: .combine)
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
                        Text(TrainerConstants.weekdayShort[day.day.isoWeekday - 1])
                            .font(.caption2.weight(day.isToday ? .semibold : .regular))
                            .foregroundStyle(day.isToday ? BrandColors.accent : BrandColors.dim)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, C.todayRingGap + C.todayLineWidth)
            .frame(height: C.weekChartHeight + C.labelHeight + DSSpacing.s1 + 2, alignment: .bottom)
            .accessibilityHidden(true)
            DSFlowLayout(spacing: DSSpacing.s2) {
                Text(C.legendTitle).font(.caption2).foregroundStyle(BrandColors.dim)
                ForEach(C.intensityOrder.reversed(), id: \.self) { intensity in
                    DSLegendItem(text: TrainerDifficultyText.intensityName(intensity), color: TrainerDifficultyStyle.fill(intensity), mark: .square)
                }
                DSLegendItem(text: C.upcomingLegend, color: BrandColors.dim, mark: .dashed)
            }
            let sentence = TrainerDifficultyText.weekSentence(week)
            if !sentence.isEmpty {
                Text(sentence).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func bar(_ day: TrainerWeekDifficultyDay) -> some View {
        let C = TrainerDifficultyConstants.self
        let shape = RoundedRectangle(cornerRadius: C.weekBarRadius, style: .continuous)
        if let score = day.score, let intensity = day.intensity, day.state == .done || day.state == .upcoming {
            let color = TrainerDifficultyStyle.fill(intensity)
            let height = max(C.minimumBarHeight, C.weekChartHeight * CGFloat(Double(score) / C.maxScore))
            Group {
                if day.state == .done {
                    shape.fill(color)
                } else {
                    shape.strokeBorder(color, style: StrokeStyle(lineWidth: C.dashedLineWidth, dash: C.dashPattern))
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
