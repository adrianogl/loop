import Insights
import SwiftUI

struct DetailedKilometerSection: View {
    let analysis: DetailedAnalysis
    @Environment(\.planZones) private var zones
    @State private var metric = DetailedKilometerMetric.pace

    private typealias T = DetailedKilometerText

    var body: some View {
        let chart = T.chart(analysis, paces: zones?.paces, metric: metric)
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            HStack(spacing: DSSpacing.s2) {
                DSSectionTitle(DetailedScreenConstants.kmTitle)
                if analysis.splits.contains(where: { $0.heartRate != nil }) {
                    DetailedMetricPicker(metric: $metric)
                }
            }
            DetailedKilometerBars(chart: chart, strides: T.strides(analysis, metric: metric))
            Text(chart.legend).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit().fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct DetailedMetricPicker: View {
    @Binding var metric: DetailedKilometerMetric

    private typealias T = DetailedScreenText

    var body: some View {
        DSSegmentBar(
            options: [
                DSSegmentOption(value: DetailedKilometerMetric.pace, title: T.kilometerPace),
                DSSegmentOption(value: .heartRate, title: T.kilometerHeartRate),
            ],
            selection: $metric
        )
        .frame(width: DetailedScreenConstants.kilometerPickerWidth)
    }
}

struct DetailedKilometerBars: View {
    let chart: DetailedKilometerChart
    let strides: DetailedStridesRow?

    private typealias C = DetailedKilometerConstants

    @ScaledMetric(relativeTo: .subheadline) private var labelWidth = C.labelWidth
    @ScaledMetric(relativeTo: .subheadline) private var valueWidth = C.valueWidth
    @ScaledMetric(relativeTo: .subheadline) private var valueSize = C.valueSize

    var body: some View {
        VStack(alignment: .leading, spacing: C.rowSpacing) {
            ForEach(chart.rows, content: row)
            if let strides { row(strides) }
        }
    }

    private func row(_ row: DetailedKilometerRow) -> some View {
        VStack(alignment: .leading, spacing: C.noteSpacing) {
            HStack(spacing: DSSpacing.s2) {
                Text(row.label).font(.subheadline).foregroundStyle(BrandColors.dim).monospacedDigit().fixedSize().frame(width: labelWidth, alignment: .leading)
                bar(row)
                value(row.value).frame(width: valueWidth, alignment: .trailing)
            }
            if let note = row.note {
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit().fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, labelWidth + DSSpacing.s2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spoken)
    }

    private func bar(_ row: DetailedKilometerRow) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: C.barRadius).fill(BrandColors.track)
                RoundedRectangle(cornerRadius: C.barRadius).fill(BrandColors.zone(row.zone)).frame(width: proxy.size.width * row.share)
                if let average = chart.average {
                    DetailedAverageLine()
                        .stroke(BrandColors.text, style: StrokeStyle(lineWidth: C.averageWidth, dash: DetailedScreenConstants.ruleDash))
                        .frame(width: C.averageWidth, height: C.barHeight + C.averageOverflow * 2)
                        .offset(x: proxy.size.width * average - C.averageWidth / 2)
                }
            }
            .frame(height: C.barHeight)
        }
        .frame(height: C.barHeight)
    }

    private func value(_ text: String) -> some View {
        Text(text).font(BrandFonts.number(valueSize)).foregroundStyle(BrandColors.text).fixedSize()
    }

    private func row(_ strides: DetailedStridesRow) -> some View {
        VStack(spacing: DSSpacing.s2) {
            Rectangle().fill(BrandColors.line).frame(height: 1)
            HStack(spacing: DSSpacing.s2) {
                Text(strides.title).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                value(strides.value)
            }
        }
        .padding(.top, DSSpacing.s1)
        .accessibilityElement(children: .combine)
    }
}

struct DetailedAverageLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}
