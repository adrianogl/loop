import Insights
import SwiftUI

struct OverallStateCard: View {
    let title: String
    let sentence: String
    let indicators: [IndicatorDumbbellData]
    var onChat: (() -> Void)?
    @Environment(\.horizontalSizeClass) private var sizeClass

    private typealias C = EvolutionConstants

    var body: some View {
        let regular = sizeClass == .regular
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                DSCardLabel(C.overallTitle)
                Spacer()
                Text(C.overallWindow).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(BrandColors.text)
            if !tally.isEmpty {
                HStack(spacing: C.tallySpacing) {
                    ForEach(tally, id: \.trend) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(item.count)").font(BrandFonts.number(20))
                            Text(EvolutionText.tallyWords(item.trend, count: item.count)).font(.caption)
                        }
                        .foregroundStyle(DSDelta.textColor(item.trend))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, C.tallyPadding)
                        .padding(.vertical, C.tallyVerticalPadding)
                        .background(DSDelta.color(item.trend).opacity(C.tallyFillOpacity), in: RoundedRectangle(cornerRadius: C.tallyRadius))
                    }
                }
            }
            if !sentence.isEmpty {
                Text(sentence)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !indicators.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(indicators) { indicator in
                        Divider().overlay(BrandColors.line)
                        row(indicator, regular: regular)
                    }
                }
            }
            if let onChat {
                AskIntelligenceButton(title: WorkoutChatConstants.askEvolution, secondary: true, action: onChat)
            }
        }
        .brandCard()
    }

    private var tally: [(trend: DSTrend, count: Int)] {
        [DSTrend.better, .worse, .same].compactMap { trend in
            let count = indicators.filter { $0.trend.shown == trend }.count
            return count > 0 ? (trend, count) : nil
        }
    }

    private func row(_ indicator: IndicatorDumbbellData, regular: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                (Text(indicator.name).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    + Text(indicator.windowed ? C.windowedSuffix : "").font(.caption2).foregroundStyle(BrandColors.dim))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let trend = indicator.trend.shown {
                    DSTrendPill(trend: trend)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(indicator.todayText)
                    .font(BrandFonts.number(17))
                    .foregroundStyle(BrandColors.text)
                if let delta = indicator.deltaText {
                    Text(delta)
                        .font(.footnote)
                        .foregroundStyle(indicator.trend.shown.map(DSDelta.textColor) ?? BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if regular, let goal = indicator.goalText {
                    Spacer(minLength: 8)
                    Text(goal)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(indicator.goalPending ? BrandColors.attentionText : BrandColors.accent)
                }
            }
        }
        .padding(.vertical, C.indicatorRowPadding)
        .accessibilityElement(children: .combine)
    }
}
