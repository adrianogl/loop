import Charts
import Insights
import SwiftUI

struct MetricGroupCard: View {
    let group: MetricGroup
    let data: [MetricKind: MetricCardData]
    var records: [PersonalRecord] = []

    private typealias C = EvolutionConstants

    var body: some View {
        VStack(spacing: TodayConstants.rowSpacing) {
            if let featured = group.featured {
                tile(featured, featured: true)
            }
            ForEach(group.pairs, id: \.first) { pair in
                HStack(alignment: .top, spacing: TodayConstants.rowSpacing) {
                    ForEach(pair, id: \.self) { kind in tile(kind, featured: false) }
                    if pair.count == 1 { Color.clear.frame(maxWidth: .infinity) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func tile(_ kind: MetricKind, featured: Bool) -> some View {
        NavigationLink(value: kind) {
            VStack(alignment: .leading, spacing: 10) {
                content(kind, featured: featured)
                if featured { CardLinkFooter(title: CardLinkConstants.details) }
            }
            .brandCard(fillsHeight: !featured)
            .recordCard(comparison(kind)?.beats == true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cardLink)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func content(_ kind: MetricKind, featured: Bool) -> some View {
        let card = data[kind]
        let change = card.flatMap { EvolutionText.change(kind: kind, stats: $0.stats) }
        let monthly = kind == .monthlyVolume ? card?.monthly ?? [] : []
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                DSCardLabel(C.metricNames[kind] ?? "").lineLimit(2)
                Spacer(minLength: 0)
                if featured { DSDelta(text: deltaText(change), trend: change?.trend.shown) }
            }
            Text(EvolutionText.value(card?.stats.current, C.metricFormats[kind]))
                .font(BrandFonts.number(featured ? 28 : 18))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if !featured { DSDelta(text: deltaText(change), trend: change?.trend.shown) }
            if let meters = kind.predictionMeters, let seconds = card?.stats.current, seconds > 0 {
                Text(WorkoutListModel.paceText(secondsPerKilometer: seconds / (meters / WorkoutConstants.metersPerKilometer)))
                    .font(BrandFonts.number(13))
                    .foregroundStyle(BrandColors.dim)
                if let comparison = comparison(kind) {
                    Text(comparison.text)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(comparison.beats ? BrandColors.record : BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if kind.comparesWithGarmin, let garmin = card?.garmin {
                    Divider().overlay(BrandColors.line)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(GarminComparisonConstants.name).font(.caption).foregroundStyle(BrandColors.dim)
                        Text(WorkoutListModel.clockText(garmin)).font(BrandFonts.number(13)).foregroundStyle(BrandColors.garmin)
                    }
                    Text(GarminComparisonText.cardGap(garmin - seconds))
                        .font(.caption)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if !monthly.isEmpty {
                MonthlyBars(monthly: monthly)
                    .frame(height: featured ? C.featuredChartHeight : C.monthlyBarHeight)
            } else if featured, let chart = card?.chart, !chart.isEmpty {
                MetricChart(data: chart, style: .featured)
            } else if !featured {
                Sparkline(points: card?.chart.average ?? [], reversed: C.reversedAxis.contains(kind), color: EvolutionColors.trendFill(change?.trend ?? .unknown))
                    .frame(height: C.sparklineHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func comparison(_ kind: MetricKind) -> PredictionRecordComparison? {
        guard let meters = kind.predictionMeters, let seconds = data[kind]?.stats.current else { return nil }
        return EvolutionText.recordComparison(predicted: seconds, meters: meters, records: records)
    }

    private func deltaText(_ change: (text: String, trend: IndicatorTrend)?) -> String {
        guard let change else { return C.noChange }
        return change.trend == .same ? C.noChange : change.text + C.periodSuffix
    }
}

private struct MonthlyBars: View {
    let monthly: [MonthlyMean]

    var body: some View {
        Chart(Array(monthly.enumerated()), id: \.offset) { index, month in
            BarMark(x: .value("Mês", month.date, unit: .month), y: .value("km", month.value))
                .foregroundStyle(BrandColors.fitness.opacity(index == monthly.count - 1 ? 1 : 0.55))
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
