import Charts
import Insights
import SwiftUI

struct MonthlyBars: View {
    let monthly: [MonthlyMean]

    var body: some View {
        Chart(Array(monthly.enumerated()), id: \.offset) { index, month in
            BarMark(x: .value("Mês", month.date, unit: .month), y: .value("km", month.value))
                .foregroundStyle(index == monthly.count - 1 ? BrandColors.text : BrandColors.neutralBar)
                .cornerRadius(3)
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: 3)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated).locale(WorkoutConstants.locale)).foregroundStyle(BrandColors.dim)
            }
        }
    }
}

struct Sparkline: View {
    let points: [ChartPoint]
    let reversed: Bool
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            let values = points.map(\.value)
            if let low = values.min(), let high = values.max(), values.count > 1 {
                let span = max(high - low, .ulpOfOne)
                let y = { (value: Double) -> Double in
                    let ratio = (value - low) / span
                    return (reversed ? ratio : 1 - ratio) * (proxy.size.height - 4) + 2
                }
                let step = proxy.size.width / Double(values.count - 1)
                Path { path in
                    for (index, value) in values.enumerated() {
                        let point = CGPoint(x: Double(index) * step, y: y(value))
                        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                if let last = values.last {
                    Circle().fill(color).frame(width: 5, height: 5).position(x: proxy.size.width, y: y(last))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
