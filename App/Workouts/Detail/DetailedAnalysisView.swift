import Insights
import SwiftData
import SwiftUI

struct DetailedAnalysisView: View {
    let activityId: Int64
    let goalEntries: [WorkoutGoalEntry]
    var plannedMeters: Double?
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @State private var model: DetailedAnalysisModel?

    private typealias C = DetailedScreenConstants

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let model {
                    DetailedAnalysisContent(model: model, written: app.narratives.written(activityId, drafts: model.drafts), status: app.narratives.status(activityId))
                } else {
                    loading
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
            app.narratives.open(activityId, drafts: loaded.drafts)
        }
    }

    private var loading: some View {
        VStack(spacing: 16) {
            BrandLoader(size: .large)
                .padding(BrandLoaderConstants.large.ringGap)
            Text(C.loadingTitle).font(.headline).foregroundStyle(BrandColors.text)
            Text(C.loadingDetail)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, FirstSyncConstants.verticalPadding)
    }
}
