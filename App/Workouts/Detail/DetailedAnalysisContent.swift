import Insights
import SwiftUI

struct DetailedAnalysisContent: View {
    let model: DetailedAnalysisModel
    let narrative: DetailedNarrative?
    let status: DetailedNarrativeStatus

    private typealias C = DetailedScreenConstants

    var body: some View {
        if let analysis = model.analysis {
            DSTwoColumns {
                header
                if let coach = model.coach(narrative: narrative, status: status) {
                    DetailedCoachSection(coach: coach).padding(.top, DSSpacing.s2)
                    if model.blocks.isEmpty {
                        DetailedKilometerSection(analysis: analysis).padding(.top, DSSpacing.s2)
                    } else {
                        DetailedBlocksSection(
                            analysis: analysis, blocks: model.blocks, texts: model.blockTexts(narrative: narrative), summaryMark: coach.mark
                        )
                        .padding(.top, DSSpacing.s2)
                    }
                }
                if !analysis.compared.isEmpty {
                    DetailedSimilarSection(analysis: analysis).padding(.top, DSSpacing.s2)
                }
            } trailing: {
                if !analysis.findings.isEmpty {
                    DetailedFindingsList(findings: analysis.findings).padding(.top, DSSpacing.s2)
                }
                if !analysis.recommendations.isEmpty {
                    DetailedRecommendationsList(recommendations: analysis.recommendations).padding(.top, DSSpacing.s2)
                }
                if let sources = model.sourcesText {
                    Text(sources).font(.caption2).foregroundStyle(BrandColors.dim)
                }
            }
        } else if model.isLoaded {
            Text(C.unavailable).font(.subheadline).foregroundStyle(BrandColors.dim).padding(.top, 16)
        }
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
        }
        .padding(.top, DSSpacing.s3)
    }
}
