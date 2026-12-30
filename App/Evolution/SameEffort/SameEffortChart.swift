import Charts
import SwiftUI

struct SameEffortChart: View {
    let data: SameEffortChartData
    let style: MetricChartStyle

    private typealias C = SameEffortViewConstants
    private var isFull: Bool { style == .full }

    var body: some View {
        Chart {
            if let limit = data.limit {
                RuleMark(y: .value("Zero", 0)).foregroundStyle(BrandColors.line)
                RuleMark(y: .value("Limite", limit))
                    .foregroundStyle(BrandColors.attention)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: C.dash))
                    .annotation(position: .top, alignment: .trailing, spacing: 0) {
                        Text(String(format: C.limitFormat, Int(limit))).font(.caption.weight(.semibold)).foregroundStyle(BrandColors.attentionText)
                    }
            }
            ForEach(data.dots) { dot in
                PointMark(x: .value("Dia", dot.date), y: .value("Valor", dot.value))
                    .foregroundStyle(dot.isCurrent ? BrandColors.fitness : BrandColors.dim.opacity(C.dotOpacity))
                    .symbolSize(data.limit == nil ? C.dotSize : C.fadeDotSize)
            }
            ForEach(Array(data.line.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Dia", point.date), y: .value("Média", point.value))
                    .foregroundStyle(BrandColors.fitness)
                    .lineStyle(StrokeStyle(lineWidth: C.lineWidth, lineJoin: .round))
            }
            if let last = data.line.last {
                PointMark(x: .value("Dia", last.date), y: .value("Média", last.value))
                    .foregroundStyle(BrandColors.accentFill)
                    .symbolSize(C.currentDotSize)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false, reversed: data.lowerIsUp, dataType: Double.self) { $0 = [data.domain.lowerBound, data.domain.upperBound] })
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: C.monthMarks)) { _ in
                if isFull { AxisGridLine().foregroundStyle(BrandColors.line) }
                AxisValueLabel(format: .dateTime.month(.abbreviated).locale(WorkoutConstants.locale)).foregroundStyle(BrandColors.dim)
            }
        }
        .chartYAxis {
            if isFull {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: C.paceMarks)) { value in
                    AxisGridLine().foregroundStyle(BrandColors.line)
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(data.limit == nil ? WorkoutListModel.clockText(number) : String(format: C.percentFormat, Int(number)))
                                .foregroundStyle(BrandColors.dim)
                        }
                    }
                }
            }
        }
        .frame(height: isFull ? C.fullHeight : C.compactHeight)
        .accessibilityHidden(true)
    }
}
