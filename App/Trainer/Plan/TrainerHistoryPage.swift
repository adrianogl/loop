import SwiftUI

struct TrainerHistoryPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        TrainerPlanPageFrame(title: PlanTopBarConstants.history) {
            if app.trainer.plan == nil, app.trainer.cycleSummaries.isEmpty {
                Text(MoreText.historyEmpty).font(.subheadline).foregroundStyle(BrandColors.text)
            }
            TrainerPlanHistoryLanes()
        }
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
    }
}
