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
            DetailedComparedTable(rows: rows)
            if let text { WrittenSectionText(item: text) }
            if !analysis.compared.isEmpty { chart }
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
            HStack {
                Text(series.direction)
                Spacer(minLength: DSSpacing.s2)
                if let average = series.averageLabel { Text(average) }
            }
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
        let low = min(points.map(\.value).min() ?? 0, series.average ?? .infinity)
        let high = max(points.map(\.value).max() ?? 1, series.average ?? -.infinity)
        let margin = max((high - low) * C.similarPadding, 0.5)
        let labeled = points.isEmpty ? [] : [0, points.count / 2, points.count - 1]
        Chart {
            if let average = series.average {
                RuleMark(y: .value("média", average))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: C.ruleDash))
            }
            ForEach(points) { point in
                LineMark(x: .value("treino", point.position), y: .value("valor", point.value))
                    .foregroundStyle(BrandColors.neutralBar)
                    .lineStyle(StrokeStyle(lineWidth: C.similarLineWidth))
                    .accessibilityHidden(true)
            }
            ForEach(points) { point in
                PointMark(x: .value("treino", point.position), y: .value("valor", point.value))
                    .symbol(point.isOutlier ? AnyChartSymbolShape(.diamond.strokeBorder(lineWidth: C.similarLineWidth)) : AnyChartSymbolShape(.circle))
                    .symbolSize(point.isCurrent ? C.similarCurrentSize : C.similarPointSize)
                    .foregroundStyle(point.isCurrent ? BrandColors.accentFill : BrandColors.neutralText)
                    .accessibilityLabel(DetailedScreenText.spoken(point))
            }
        }
        .chartYScale(domain: (low - margin)...(high + margin))
        .chartXScale(domain: 0...max(points.count - 1, 1), range: .plotDimension(padding: DSSpacing.s3))
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: labeled) { value in
                AxisValueLabel(anchor: anchor(value.as(Int.self) ?? 0, count: points.count)) {
                    if let index = value.as(Int.self), points.indices.contains(index) { Text(points[index].dateLabel).font(.footnote) }
                }
            }
        }
        .frame(height: C.similarChartHeight + DSSpacing.s5)
    }

    private func anchor(_ index: Int, count: Int) -> UnitPoint {
        index == 0 ? .topLeading : index == count - 1 ? .topTrailing : .top
    }
}
