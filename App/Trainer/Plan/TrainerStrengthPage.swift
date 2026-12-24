import SwiftUI

struct TrainerStrengthPage: View {
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.strength) {
            TrainerPlanStrengthCard { sheet = $0 }
        }
        .dsModal(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
    }
}
