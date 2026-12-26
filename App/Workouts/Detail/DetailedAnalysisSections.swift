import Insights
import SwiftUI

struct DetailedMetricRow: View {
    let tiles: [DetailedMetricTile]
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = DetailedScreenConstants

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s3)) : AnyLayout(HStackLayout(alignment: .top, spacing: DSSpacing.s2))
        VStack(spacing: DSSpacing.s3) {
            Rectangle().fill(BrandColors.line).frame(height: 1)
            layout {
                ForEach(tiles) { tile in
                    if tile.id != tiles.first?.id { Spacer(minLength: 0) }
                    content(tile)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(BrandColors.line).frame(height: 1)
        }
    }

    private func content(_ tile: DetailedMetricTile) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(tile.caption).font(.footnote).foregroundStyle(BrandColors.dim)
            (Text(tile.value) + Text(tile.unit ?? "")).font(BrandFonts.number(C.metricValueSize)).foregroundStyle(BrandColors.text)
            if let status = tile.status { Text(status).font(.footnote.weight(.semibold)).foregroundStyle(color(tile.tone)) }
        }
        .lineLimit(1)
        .minimumScaleFactor(DSStatConstants.minimumScale)
        .accessibilityElement(children: .combine)
    }

    private func color(_ tone: DetailedMetricTone) -> Color {
        switch tone {
        case .better: BrandColors.accent
        case .worse: BrandColors.attentionText
        case .neutral: BrandColors.dim
        }
    }
}

struct DetailedFindingsList: View {
    let findings: [DetailedFinding]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSectionTitle(DetailedScreenConstants.findingsTitle)
            ForEach(findings) { finding in
                Rectangle().fill(BrandColors.line).frame(height: 1)
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    Text(finding.title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(finding.tone == .fix ? BrandColors.attentionText : BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(finding.bars, id: \.label) { DetailedBarRow(bar: $0) }
                    if !finding.text.isEmpty {
                        Text(finding.text).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

struct DetailedBarRow: View {
    let bar: DetailedBar

    @ScaledMetric(relativeTo: .footnote) private var labelWidth = DetailedScreenConstants.barLabelWidth
    @ScaledMetric(relativeTo: .footnote) private var valueWidth = DetailedScreenConstants.barValueWidth

    var body: some View {
        HStack(spacing: DSSpacing.s2) {
            Text(bar.label).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true).frame(width: labelWidth, alignment: .leading)
            DSProgressBar(value: bar.share, color: bar.isCurrent ? BrandColors.accentFill : BrandColors.neutralBar, height: DetailedScreenConstants.barHeight)
            Text(bar.value).font(.footnote.weight(.bold)).foregroundStyle(BrandColors.text).monospacedDigit().lineLimit(1).frame(width: valueWidth, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(bar.label): \(bar.value)")
    }
}

struct DetailedRecommendationsList: View {
    let recommendations: [DetailedRecommendation]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSectionTitle(DetailedScreenConstants.recommendationsTitle)
            ForEach(recommendations) { item in
                Rectangle().fill(BrandColors.line).frame(height: 1)
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(item.title).font(.callout.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(item.reason).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct DetailedCoachSection: View {
    let coach: CoachText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(DetailedScreenConstants.coachTitle)
            DetailedCoachText(coach: coach)
        }
    }
}

struct DetailedCoachText: View {
    let coach: CoachText
    var showsMark = true

    private typealias C = DetailedNarrativeConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ForEach(Array(coach.text.components(separatedBy: C.paragraphSeparator).enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph)
                    .font(.callout)
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsMark { mark }
        }
        .frame(maxWidth: DetailedScreenConstants.contentMaxWidth, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var mark: some View {
        switch coach.mark {
        case .gemini: DSAIMark(text: C.geminiMark)
        case .waiting: caption(C.waitingMark)
        case .app: caption(C.appMark)
        case .limit: caption(C.limitMark)
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(BrandColors.dim)
            .fixedSize(horizontal: false, vertical: true)
    }
}
