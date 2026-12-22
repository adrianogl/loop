import Insights
import SwiftData
import SwiftUI

struct DetailedAnalysisView: View {
    let activityId: Int64
    let goalEntries: [WorkoutGoalEntry]
    var plannedMeters: Double?
    @Environment(\.modelContext) private var context
    @State private var model: DetailedAnalysisModel?

    private typealias C = DetailedScreenConstants

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let model {
                    content(model)
                } else {
                    writing
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, 32)
        }
        .background(BrandBackground())
        .navigationTitle(C.screenTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let loaded = DetailedAnalysisModel(activityId: activityId, goalEntries: goalEntries, plannedMeters: plannedMeters, context: context)
            model = loaded
            await loaded.generateCoach()
        }
    }

    @ViewBuilder
    private func content(_ model: DetailedAnalysisModel) -> some View {
        if let analysis = model.analysis {
            DSTwoColumns {
                header(model)
                if !analysis.compared.isEmpty {
                    DetailedSimilarSection(analysis: analysis).padding(.top, DSSpacing.s2)
                }
                DetailedKilometerSection(analysis: analysis).padding(.top, DSSpacing.s2)
            } trailing: {
                if !analysis.findings.isEmpty {
                    DetailedFindingsList(findings: analysis.findings).padding(.top, DSSpacing.s2)
                }
                if !analysis.recommendations.isEmpty {
                    DetailedRecommendationsList(recommendations: analysis.recommendations).padding(.top, DSSpacing.s2)
                }
                DetailedCoachText(state: model.coach).padding(.top, DSSpacing.s2)
                if let sources = model.sourcesText {
                    Text(sources).font(.caption2).foregroundStyle(BrandColors.dim)
                }
            }
        } else if model.isLoaded {
            Text(C.unavailable).font(.subheadline).foregroundStyle(BrandColors.dim).padding(.top, 16)
        }
    }

    private var writing: some View {
        VStack(spacing: 16) {
            BrandLoader(size: .large)
                .padding(BrandLoaderConstants.large.ringGap)
            Text(C.writingTitle).font(.headline).foregroundStyle(BrandColors.text)
            Text(C.writingDetail)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, FirstSyncConstants.verticalPadding)
    }

    private func header(_ model: DetailedAnalysisModel) -> some View {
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
