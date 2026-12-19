import Insights
import SwiftUI

struct TrainerWeekDifficultyScore: View {
    let week: TrainerWeekDifficulty

    var body: some View {
        if let score = week.score {
            VStack(alignment: .trailing, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s1) {
                    Text("\(score)").font(BrandFonts.number(TrainerDifficultyConstants.weekScoreSize)).foregroundStyle(TrainerDifficultyStyle.text(score))
                    Text(TrainerDifficultyConstants.outOf).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                if let caption = TrainerDifficultyText.weekCaption(week) {
                    Text(caption).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

struct TrainerWeekDifficultyChart: View {
    let week: TrainerWeekDifficulty

    var body: some View {
        let C = TrainerDifficultyConstants.self
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if week.score != nil {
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
                .frame(height: C.weekChartHeight + C.labelHeight + DSSpacing.s1 + 2, alignment: .bottom)
                .accessibilityHidden(true)
                DSFlowLayout(spacing: DSSpacing.s2) {
                    ForEach(TrainerDifficultyStyle.legend, id: \.score) { item in
                        DSLegendItem(text: C.bandNames[item.band] ?? "", color: TrainerDifficultyStyle.fill(item.score), mark: .square)
                    }
                    DSLegendItem(text: C.upcomingLegend, color: BrandColors.dim, mark: .dashed)
                }
            }
            Text(TrainerDifficultyText.weekSentence(week))
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func bar(_ day: TrainerWeekDifficultyDay) -> some View {
        let C = TrainerDifficultyConstants.self
        let shape = RoundedRectangle(cornerRadius: C.weekBarRadius, style: .continuous)
        if let score = day.score, day.state == .done || day.state == .upcoming {
            let height = max(C.minimumBarHeight, C.weekChartHeight * CGFloat(Double(score) / C.maxScore))
            Group {
                if day.state == .done {
                    shape.fill(TrainerDifficultyStyle.fill(score))
                } else {
                    shape.strokeBorder(
                        TrainerDifficultyStyle.fill(score).opacity(C.dashedOpacity),
                        style: StrokeStyle(lineWidth: C.dashedLineWidth, dash: C.dashPattern)
                    )
                }
            }
            .overlay { if day.isToday { shape.strokeBorder(BrandColors.accent, lineWidth: C.todayLineWidth) } }
            .frame(height: height)
        } else {
            RoundedRectangle(cornerRadius: C.restBarRadius, style: .continuous)
                .fill(BrandColors.line)
                .frame(height: C.restBarHeight)
        }
    }
}
