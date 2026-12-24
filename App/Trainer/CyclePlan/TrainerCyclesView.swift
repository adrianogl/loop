import Insights
import SwiftUI

struct TrainerCyclesView: View {
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?

    private typealias T = TrainerCyclesText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollView {
            if let plan = model.plan, plan.cycle != nil {
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    TrainerCycleOutlookView(outlook: TrainerEngine.cycleOutlook(plan, today: model.visibleReferenceDay))
                    Text(T.caption).font(.caption).foregroundStyle(BrandColors.dim)
                    if let record = plan.cycleRecords.last {
                        Text(record.reason).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        if model.closedCycleReview != nil {
                            NavigationLink(value: TrainerRoute.cycle) { DSTextLink(title: T.reviewLink) }.buttonStyle(.cardLink)
                        }
                        Button { sheet = .editPlan } label: { DSTextLink(title: T.changeProgression) }.buttonStyle(.cardLink)
                        TrainerKeepPeakButton()
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.vertical, DSSpacing.s3)
            } else {
                Text(TrainerCycleText.unavailable).font(.subheadline).foregroundStyle(BrandColors.dim).padding(BrandConstants.screenPadding)
            }
        }
        .background(BrandBackground())
        .navigationTitle(T.title)
        .navigationBarTitleDisplayMode(.inline)
        .dsModal(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
    }
}

struct TrainerKeepPeakButton: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if let peak = app.trainer.keepablePeakMeters {
            Button(TrainerCyclesText.keep(peak)) { Task { await app.trainer.keepPeak() } }
                .buttonStyle(.ds(.text))
                .disabled(app.trainer.isWorking)
        }
    }
}
