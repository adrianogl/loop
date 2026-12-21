import Charts
import Metrics
import SwiftUI
import LoopCore

struct RaceBlockCard: View {
    let block: [BlockWeek]
    let today: Day
    let reading: String
    var longest: [Day: Double] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSSectionTitle(RacesConstants.blockTitle)
            Chart {
                ForEach(block, id: \.start) { week in
                    BarMark(x: .value("Semana", week.start.chartDate, unit: .weekOfYear), y: .value("km", week.km))
                        .foregroundStyle(week.projected ? BrandColors.track : BrandColors.neutralBar)
                        .annotation(position: .overlay) {
                            if week.projected {
                                Rectangle()
                                    .strokeBorder(BrandColors.dim, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            }
                        }
                }
                ForEach(block.filter { longest[$0.start] != nil }, id: \.start) { week in
                    LineMark(x: .value("Semana", week.start.chartDate, unit: .weekOfYear), y: .value("Longão", longest[week.start] ?? 0))
                        .foregroundStyle(BrandColors.text)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                    PointMark(x: .value("Semana", week.start.chartDate, unit: .weekOfYear), y: .value("Longão", longest[week.start] ?? 0))
                        .foregroundStyle(BrandColors.text)
                        .symbolSize(16)
                }
                RuleMark(x: .value("Hoje", today.weekStart.chartDate, unit: .weekOfYear))
                    .foregroundStyle(BrandColors.accent)
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                    AxisValueLabel().foregroundStyle(BrandColors.dim)
                }
            }
            .frame(height: RacesConstants.blockChartHeight)
            Text(longest.isEmpty ? RacesConstants.blockLegend : RacesConstants.blockLegendWithLong).font(.caption2).foregroundStyle(BrandColors.dim)
            Text(reading)
                .font(.subheadline)
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, DSLaneConstants.groupTop)
    }
}
