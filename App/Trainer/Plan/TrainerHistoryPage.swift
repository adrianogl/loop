import SwiftUI

struct TrainerHistoryPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.history) {
            if app.trainer.plan == nil, app.trainer.cycleSummaries.isEmpty {
                Text(MoreText.historyEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            TrainerPlanHistoryCard(startsExpanded: true)
        }
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
    }
}
