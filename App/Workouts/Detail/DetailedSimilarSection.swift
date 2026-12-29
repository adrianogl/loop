import Charts
import Insights
import SwiftUI

struct DetailedSimilarSection: View {
    let analysis: DetailedAnalysis
    let rows: [DetailedComparedRow]
    let text: WrittenSection?
    @State private var kind: DetailedMetricKind

    private typealias C = DetailedScreenConstants
    private typealias T = DetailedScreenText

    init(analysis: DetailedAnalysis, rows: [DetailedComparedRow], text: WrittenSection?) {
        self.analysis = analysis
        self.rows = rows
        self.text = text
        _kind = State(initialValue: analysis.comparison?.headline.lead ?? .pace)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSectionTitle(NarrativeDraftConstants.sectionTitles[.compared] ?? "")
            if !analysis.compared.isEmpty { chart }
            DetailedComparedTable(rows: rows)
            if let text { WrittenSectionText(item: text) }
        }
    }

    @ViewBuilder
    private var chart: some View {
        let series = T.series(analysis, kind: kind)
        DSSegmentBar(
            options: DetailedMetricKind.allCases.map { kind in
                DSSegmentOption(value: kind, title: T.metricTitles[kind] ?? "", isEnabled: analysis.comparison?.metric(kind)?.average != nil)
            },
            selection: $kind
        )
        DetailedSimilarChart(series: series)
        VStack(alignment: .leading, spacing: 2) {
            if let legend = series.legend { Text(legend).monospacedDigit().fixedSize(horizontal: false, vertical: true) }
            if let note = series.outlierNote { Text("◇\u{FE0E} " + note).fixedSize(horizontal: false, vertical: true) }
        }
        .font(.footnote)
        .foregroundStyle(BrandColors.dim)
    }
}

struct DetailedSimilarChart: View {
    let series: DetailedSimilarSeries

    private typealias C = DetailedScreenConstants

    var body: some View {
        let points = series.points
        let values = points.map(\.value) + [series.average].compactMap { $0 }
        let low = values.min() ?? 0
        let high = max(values.max() ?? 1, low + 1)
        Chart {
            if let average = series.average {
                RuleMark(y: .value("média", average))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: C.ruleDash))
                    .accessibilityHidden(true)
                ForEach(points) { point in
                    RuleMark(x: .value("treino", point.position), yStart: .value("média", average), yEnd: .value("valor", point.value))
                        .foregroundStyle(point.isCurrent ? BrandColors.accentFill : BrandColors.neutralBar)
                        .lineStyle(StrokeStyle(lineWidth: C.similarStemWidth))
                        .accessibilityHidden(true)
                }
            }
            ForEach(points) { point in
                PointMark(x: .value("treino", point.position), y: .value("valor", point.value))
                    .symbol(point.isOutlier ? AnyChartSymbolShape(.diamond.strokeBorder(lineWidth: C.similarOutlierWidth)) : AnyChartSymbolShape(.circle))
                    .symbolSize(point.isCurrent ? C.similarCurrentSize : C.similarPointSize)
                    .foregroundStyle(point.isCurrent ? BrandColors.accentFill : BrandColors.neutralText)
                    .annotation(position: point.isAbove ? .top : .bottom, spacing: DSSpacing.s1, overflowResolution: .init(x: .disabled, y: .disabled)) {
                        Text(point.valueLabel).font(BrandFonts.number(C.similarValueSize)).foregroundStyle(BrandColors.text).fixedSize()
                    }
                    .accessibilityLabel(DetailedScreenText.spoken(point))
            }
        }
        .chartYScale(domain: low...high, range: .plotDimension(padding: C.similarValuePadding))
        .chartXScale(domain: 0...max(points.count - 1, 1), range: .plotDimension(padding: C.similarSidePadding))
        .chartYAxis(.hidden)
        .chartXAxis(.hidden)
        .frame(height: C.similarPlotHeight)
        .padding(.bottom, C.similarDateHeight)
        .overlay { dates }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private var dates: some View {
        GeometryReader { proxy in
            let step = (proxy.size.width - C.similarSidePadding * 2) / CGFloat(max(series.points.count - 1, 1))
            ForEach(series.points) { point in
                date(point).position(x: C.similarSidePadding + step * CGFloat(point.position), y: C.similarPlotHeight + C.similarDateHeight / 2)
            }
        }
        .accessibilityHidden(true)
    }

    private func date(_ point: DetailedSimilarPoint) -> some View {
        Text(point.dateLabel)
            .font(.caption.weight(point.isCurrent ? .bold : .regular))
            .foregroundStyle(point.isCurrent ? BrandColors.text : BrandColors.dim)
            .monospacedDigit()
            .fixedSize()
    }
}
