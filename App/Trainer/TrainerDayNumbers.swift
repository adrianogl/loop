import Insights
import SwiftUI

struct TrainerDayNumbers: View {
    let difficulty: TrainerWorkoutDifficulty
    let items: [DSStatItem]
    let width: CGFloat

    private typealias C = TrainerDayScreenConstants

    var body: some View {
        HStack(alignment: .center, spacing: C.numbersSpacing) {
            TrainerPlannedLoad(difficulty: difficulty).frame(width: width * C.loadShare)
            ForEach(items) { item in
                DSStatNumber(item: item).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .dsRuled()
    }
}
