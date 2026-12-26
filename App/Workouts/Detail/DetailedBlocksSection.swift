import Insights
import SwiftUI

struct DetailedBlocksSection: View {
    let analysis: DetailedAnalysis
    let blocks: [DetailedBlock]
    let texts: [String: [WrittenPart]]
    var oldTexts: [String: String] = [:]
    @Environment(\.planZones) private var zones
    @State private var metric = DetailedKilometerMetric.pace

    private typealias C = DetailedBlockConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            HStack(spacing: DSSpacing.s2) {
                DSSectionTitle(C.sectionTitle)
                if blocks.contains(where: { $0.heartRate != nil }) { DetailedMetricPicker(metric: $metric) }
            }
            ForEach(blocks) { block in
                if block.id != blocks.first?.id { Rectangle().fill(BrandColors.line).frame(height: 1) }
                row(block)
            }
        }
    }

    private func row(_ block: DetailedBlock) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(block.title)
                    Spacer(minLength: DSSpacing.s2)
                    if let result = DetailedBlockText.result(block, metric: metric) { Text(result).monospacedDigit() }
                }
                .font(.callout.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                if let caption = DetailedBlockText.caption(block, metric: metric, explains: block.id == firstChart) {
                    Text(caption).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit().fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            if block.showsChart {
                DetailedRepBars(block: block, metric: metric, zone: analysis.zone(forPace: DetailedBlockBuilder.targetPace(block.target) ?? block.pace, paces: zones?.paces))
            }
            if let text = oldTexts[block.id] {
                Text(text.unbrokenPace).font(.callout).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            } else if let parts = texts[block.id] {
                WrittenPartsView(parts: parts)
            }
        }
    }

    private var firstChart: String? { blocks.first { $0.showsChart }?.id }
}

struct DetailedRepBars: View {
    let block: DetailedBlock
    let metric: DetailedKilometerMetric
    let zone: Int

    private typealias C = DetailedBlockConstants
    private typealias K = DetailedScreenConstants

    var body: some View {
        let chart = DetailedBlockBuilder.chart(block, metric: metric)
        VStack(spacing: DSSpacing.s1) {
            HStack(alignment: .bottom, spacing: K.kilometerSpacing) {
                ForEach(Array(block.reps.enumerated()), id: \.element.id) { index, rep in
                    UnevenRoundedRectangle(topLeadingRadius: K.kilometerRadius, topTrailingRadius: K.kilometerRadius)
                        .fill(BrandColors.zone(zone))
                        .frame(height: K.kilometerChartHeight * chart.shares[index])
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(DetailedBlockText.spoken(rep, block: block, metric: metric))
                }
            }
            .frame(height: K.kilometerChartHeight, alignment: .bottom)
            .background { chart.band.map(targetFill) }
            .overlay { chart.band.map(targetLines) }
            HStack(spacing: K.kilometerSpacing) {
                ForEach(block.reps) { rep in
                    Text(isLabeled(rep.id) ? "\(rep.id)" : "")
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func isLabeled(_ id: Int) -> Bool {
        block.reps.count <= C.maxLabels || id == 1 || id.isMultiple(of: C.labelStep)
    }

    private func targetFill(_ band: ClosedRange<Double>) -> some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(BrandColors.text.opacity(C.targetFillOpacity))
                .frame(height: proxy.size.height * (band.upperBound - band.lowerBound))
                .offset(y: proxy.size.height * (1 - band.upperBound))
        }
    }

    private func targetLines(_ band: ClosedRange<Double>) -> some View {
        GeometryReader { proxy in
            Path { path in
                for share in [band.upperBound, band.lowerBound] {
                    let y = proxy.size.height * (1 - share)
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: y))
                }
            }
            .stroke(BrandColors.text, style: StrokeStyle(lineWidth: C.targetLineWidth, dash: K.ruleDash))
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
