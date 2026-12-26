import Insights
import SwiftUI

struct DetailedAnalysisContent: View {
    let model: DetailedAnalysisModel
    let written: WrittenAnalysis
    let status: DetailedNarrativeStatus

    private typealias C = DetailedScreenConstants

    var body: some View {
        if let analysis = model.analysis {
            DSInterleavedColumns {
                column {
                    header
                    DetailedWrittenText(written: written, kinds: C.openingKinds)
                }
                .accessibilitySortPriority(C.openingPriority)
                column {
                    if model.blocks.isEmpty {
                        DetailedKilometerSection(analysis: analysis)
                    } else {
                        DetailedBlocksSection(analysis: analysis, blocks: model.blocks, texts: written.parts, oldTexts: written.oldBlocks)
                    }
                    if !model.compared.isEmpty {
                        DetailedSimilarSection(analysis: analysis, rows: model.compared, text: written.sections([.compared]).first)
                    }
                }
                .accessibilitySortPriority(C.trailingPriority)
                column {
                    DetailedWrittenText(written: written, kinds: C.closingKinds)
                    VStack(alignment: .leading, spacing: DSSpacing.s2) {
                        WrittenMarkLabel(sources: written.sources)
                        if let sources = model.sourcesText { WrittenCaption(text: sources) }
                    }
                }
                .accessibilitySortPriority(C.closingPriority)
            }
            .accessibilityElement(children: .contain)
        } else if model.isLoaded {
            Text(C.unavailable).font(.subheadline).foregroundStyle(BrandColors.dim).padding(.top, 16)
        }
    }

    private func column(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.sectionTop, content: content).frame(maxWidth: .infinity, alignment: .topLeading).accessibilityElement(children: .contain)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if let headline = model.analysis?.comparison?.headline {
                DSAnswerHeadline(primary: headline.primary, secondary: headline.secondary, level: .subpage)
            }
            Text(model.caption)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            if !model.tiles.isEmpty {
                DetailedMetricRow(tiles: model.tiles).padding(.top, DSSpacing.s2)
            }
            DetailedStatusCaption(status: status)
        }
        .padding(.top, DSSpacing.s3)
    }
}
