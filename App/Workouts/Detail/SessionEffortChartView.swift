import Charts
import SwiftUI
import WorkoutAnalysis

struct SessionEffortChartView: View {
    let chart: SessionEffortChart
    let metric: EffortMetric
    @Binding var selection: Double?

    private typealias C = SessionEffortConstants

    var body: some View {
        let domain = SessionEffortScale.domain(chart, metric: metric)
        let lines = metric == .pace ? chart.pace : [ChartData.thinned(chart.heartRate, limit: WorkoutDetailConstants.maxChartPoints) { $0.value }]
        Chart {
            if let mark = selection.flatMap(chart.mark(at:)) {
                RectangleMark(
                    xStart: .value("início", mark.from), xEnd: .value("fim", mark.to),
                    yStart: .value("de", domain.lowerBound), yEnd: .value("até", domain.upperBound)
                )
                .foregroundStyle(BrandColors.text.opacity(C.markHighlightOpacity))
            }
            ForEach(Array((metric == .pace ? chart.paceBands : chart.heartRateBands).enumerated()), id: \.offset) { _, band in
                let range = SessionEffortScale.range(band, metric: metric, in: domain)
                RectangleMark(
                    xStart: .value("início", band.from), xEnd: .value("fim", band.to),
                    yStart: .value("de", range.lowerBound), yEnd: .value("até", range.upperBound)
                )
                .foregroundStyle(BrandColors.zone(C.targetColorZone).opacity(C.bandOpacity))
                .cornerRadius(C.bandCornerRadius)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                ForEach(Array(line.enumerated()), id: \.offset) { _, point in
                    LineMark(
                        x: .value("tempo", point.x), y: .value("valor", SessionEffortScale.position(point.value, metric: metric, in: domain)),
                        series: .value("trecho", index)
                    )
                    .foregroundStyle(BrandColors.text)
                    .lineStyle(StrokeStyle(lineWidth: C.lineWidth, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .chartXScale(domain: 0 ... max(chart.end, 1))
        .chartYScale(domain: domain)
        .chartXSelection(value: $selection)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: C.axisMarks)) { value in
                AxisGridLine().foregroundStyle(BrandColors.line)
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(metric == .pace ? WorkoutFormat.clock(-number) : "\(Int(number))").foregroundStyle(BrandColors.dim)
                    }
                }
            }
        }
        .frame(height: C.chartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SessionEffortText.accessibility(chart, metric: metric))
    }
}
