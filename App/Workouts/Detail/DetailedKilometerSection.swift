import Insights
import SwiftUI
import WorkoutAnalysis

struct DetailedKilometerSection: View {
    let analysis: DetailedAnalysis
    @Environment(\.planZones) private var zones
    @State private var metric = DetailedKilometerMetric.pace

    private typealias C = DetailedScreenConstants
    private typealias T = DetailedScreenText

    var body: some View {
        let rows = analysis.kilometers(paces: zones?.paces)
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(spacing: DSSpacing.s2) {
                DSSectionTitle(C.kmTitle)
                if rows.contains(where: { $0.split.heartRate != nil }) {
                    DSSegmentBar(
                        options: [
                            DSSegmentOption(value: DetailedKilometerMetric.pace, title: T.kilometerPace),
                            DSSegmentOption(value: .heartRate, title: T.kilometerHeartRate),
                        ],
                        selection: $metric
                    )
                    .frame(width: C.kilometerPickerWidth)
                }
            }
            DetailedKilometerBars(rows: rows, metric: metric)
            footer(rows)
        }
    }

    private func footer(_ rows: [DetailedKilometer]) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            DSFlowLayout(spacing: DSSpacing.s3) {
                ForEach(T.legend(rows, analysis: analysis)) { item in
                    DetailedSwatchText(text: item.text, color: BrandColors.zone(item.zone))
                }
                ForEach(T.climbs(rows), id: \.self) { DetailedSwatchText(text: $0, color: BrandColors.neutralBar) }
            }
            ForEach(T.notes(rows, analysis: analysis), id: \.self) { note in
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct DetailedSwatchText: View {
    let text: String
    let color: Color

    @ScaledMetric(relativeTo: .footnote) private var side = 10

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            RoundedRectangle(cornerRadius: DetailedScreenConstants.kilometerRadius).fill(color).frame(width: side, height: side)
            Text(text).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit().fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct DetailedKilometerBars: View {
    let rows: [DetailedKilometer]
    let metric: DetailedKilometerMetric

    private typealias C = DetailedScreenConstants

    var body: some View {
        VStack(spacing: DSSpacing.s1) {
            HStack(alignment: .bottom, spacing: C.kilometerSpacing) {
                ForEach(rows) { row in
                    UnevenRoundedRectangle(topLeadingRadius: C.kilometerRadius, topTrailingRadius: C.kilometerRadius)
                        .fill(row.isClimb ? BrandColors.neutralBar : BrandColors.zone(row.zone))
                        .frame(height: C.kilometerChartHeight * share(row))
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(DetailedScreenText.spoken(row))
                }
            }
            .frame(height: C.kilometerChartHeight, alignment: .bottom)
            HStack(spacing: C.kilometerSpacing) {
                ForEach(rows) { row in
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: row.id == 1 ? .leading : row.id == rows.count ? .trailing : .center) {
                            if labeled.contains(row.id) {
                                Text(row.id == 1 ? "km 1" : "\(row.id)").font(.footnote).foregroundStyle(BrandColors.dim).fixedSize()
                            }
                        }
                }
            }
            .frame(height: DSSpacing.s4)
            .accessibilityHidden(true)
        }
    }

    private var labeled: Set<Int> {
        let count = rows.count
        let step = count >= C.kilometerAxisLongFrom ? C.kilometerAxisStepLong : C.kilometerAxisStepShort
        let margin = Double(step) * C.kilometerAxisMargin
        let middle = stride(from: step, to: count, by: step).filter { Double($0 - 1) >= margin && Double(count - $0) >= margin }
        return Set(middle + [1, count])
    }

    private func amount(_ row: DetailedKilometer) -> Double? {
        metric == .pace ? -row.split.paceSeconds : row.split.heartRate
    }

    private func share(_ row: DetailedKilometer) -> Double {
        let values = rows.compactMap(amount)
        guard let value = amount(row), let low = values.min(), let high = values.max() else { return 0 }
        let range = max(high - low, metric == .pace ? C.kilometerPaceRange : C.kilometerHeartRateRange)
        return 1 - (high - value) / range * (1 - C.kilometerMinimumShare)
    }
}
