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

struct DetailedWrittenText: View {
    let written: WrittenAnalysis
    let kinds: [NarrativeSectionKind]

    private typealias C = DetailedNarrativeConstants

    var body: some View {
        if kinds.contains(.summary), let summary = written.oldSummary {
            WrittenTextView(title: WrittenViewConstants.coachTitle, texts: summary.components(separatedBy: C.paragraphSeparator).map { WrittenText(text: $0, source: .gemini) }, showsMark: false)
        }
        let sections = written.sections(kinds)
        if !sections.isEmpty { WrittenSectionsView(sections: sections, showsMark: false) }
    }
}

struct DetailedStatusCaption: View {
    let status: DetailedNarrativeStatus

    private typealias C = DetailedNarrativeConstants

    var body: some View {
        switch status {
        case .writing: WrittenCaption(text: C.waitingMark)
        case .limit: WrittenCaption(text: C.limitMark)
        case .app: EmptyView()
        }
    }
}
