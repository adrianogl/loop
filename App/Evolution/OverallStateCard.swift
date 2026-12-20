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
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(C.overallWindow).font(.caption).foregroundStyle(BrandColors.dim)
                Text(title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(BrandColors.text)
                if !sentence.isEmpty {
                    Text(sentence)
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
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

    private func row(_ indicator: IndicatorDumbbellData, regular: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: C.indicatorValueSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                (Text(indicator.name).font(.subheadline).foregroundStyle(BrandColors.text)
                    + Text(indicator.windowed ? C.windowedSuffix : "").font(.caption2).foregroundStyle(BrandColors.dim))
                if regular, let goal = indicator.goalText {
                    Text(goal)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(indicator.goalPending ? BrandColors.attentionText : BrandColors.ready)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(indicator.todayText)
                .font(BrandFonts.number(17))
                .foregroundStyle(BrandColors.text)
            if let trend = indicator.trend.shown, let delta = indicator.shortDeltaText {
                OverallTrendDelta(trend: trend, text: delta)
            }
        }
        .padding(.vertical, C.indicatorRowPadding)
        .accessibilityElement(children: .combine)
    }
}

struct OverallTrendDelta: View {
    let trend: DSTrend
    let text: String

    private typealias C = EvolutionConstants

    var body: some View {
        HStack(spacing: DSSpacing.s1) {
            Image(systemName: Self.symbol(trend))
                .font(.system(size: C.trendSymbolSize, weight: .bold))
                .accessibilityLabel(DSDelta.word(trend))
            Text(text).font(.footnote.weight(.semibold).monospacedDigit())
        }
        .foregroundStyle(Self.color(trend))
    }

    static func symbol(_ trend: DSTrend) -> String {
        switch trend {
        case .better: C.trendBetterSymbol
        case .worse: C.trendWorseSymbol
        case .same: C.trendSameSymbol
        }
    }

    static func color(_ trend: DSTrend) -> Color {
        switch trend {
        case .better: BrandColors.ready
        case .worse: BrandColors.attentionText
        case .same: BrandColors.dim
        }
    }
}
