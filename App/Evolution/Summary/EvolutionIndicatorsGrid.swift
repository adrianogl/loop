import Insights
import SwiftUI

struct EvolutionIndicatorsGrid: View {
    let indicators: [IndicatorDumbbellData]
    let cards: [MetricKind: MetricCardData]

    private typealias C = EvolutionSummaryConstants

    private var rows: [[IndicatorDumbbellData]] {
        let shown = C.gridIndicators.compactMap { kind in indicators.first { $0.kind == kind && $0.today != nil } }
        return stride(from: 0, to: shown.count, by: C.gridColumns).map { Array(shown[$0..<min($0 + C.gridColumns, shown.count)]) }
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows, id: \.first?.id) { row in
                HStack(spacing: 0) {
                    ForEach(row) { indicator in
                        let isLeading = indicator.id == row.first?.id
                        tile(indicator)
                            .padding(isLeading ? .trailing : .leading, DSSpacing.s4)
                            .overlay(alignment: .leading) {
                                if !isLeading { Rectangle().fill(BrandColors.line).frame(width: 1) }
                            }
                    }
                    if row.count < C.gridColumns { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
                .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
        }
    }

    private func tile(_ indicator: IndicatorDumbbellData) -> some View {
        NavigationLink(value: EvolutionRoute.metric(indicator.kind.metric)) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: DSSpacing.s2) {
                    Text(indicator.name).font(.caption).foregroundStyle(BrandColors.dim)
                    Spacer(minLength: 0)
                    CardLinkChevron()
                }
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(indicator.todayText)
                        .font(BrandFonts.number(C.tileValueSize))
                        .foregroundStyle(BrandColors.text)
                    if let text = indicator.shortDeltaText, let trend = indicator.trend.shown {
                        DSDelta(text: text, trend: trend)
                    }
                }
                TrendSparkline(points: cards[indicator.kind.metric]?.chart.average ?? [], reversed: indicator.lowerIsBetter)
                    .frame(height: C.sparklineHeight)
                    .padding(.top, DSSpacing.s1)
            }
            .padding(.vertical, DSSpacing.s3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cardLink)
        .accessibilityElement(children: .combine)
    }
}

struct TrendSparkline: View {
    let points: [ChartPoint]
    let reversed: Bool

    private typealias C = EvolutionSummaryConstants

    var body: some View {
        GeometryReader { proxy in
            if let positions = positions(in: proxy.size), let first = positions.first, let last = positions.last {
                Path { path in
                    path.move(to: first)
                    positions.dropFirst().forEach { path.addLine(to: $0) }
                }
                .stroke(BrandColors.fitness, style: StrokeStyle(lineWidth: C.sparklineWidth, lineCap: .round, lineJoin: .round))
                Circle().fill(BrandColors.background)
                    .overlay(Circle().strokeBorder(BrandColors.fitness, lineWidth: C.ruleWidth))
                    .frame(width: C.sparklineDot, height: C.sparklineDot)
                    .position(first)
                Circle().fill(BrandColors.fitness)
                    .frame(width: C.sparklineDot, height: C.sparklineDot)
                    .position(last)
            }
        }
        .accessibilityHidden(true)
    }

    private func positions(in size: CGSize) -> [CGPoint]? {
        guard points.count > 1, let first = points.first?.date, let last = points.last?.date, last > first,
              let low = points.map(\.value).min(), let high = points.map(\.value).max() else { return nil }
        let inset = C.sparklineDot / 2
        let span = max(high - low, .ulpOfOne)
        let duration = last.timeIntervalSince(first)
        return points.map { point in
            let ratio = high == low ? 0.5 : (point.value - low) / span
            return CGPoint(
                x: inset + (size.width - inset * 2) * point.date.timeIntervalSince(first) / duration,
                y: inset + (size.height - inset * 2) * (reversed ? ratio : 1 - ratio)
            )
        }
    }
}
