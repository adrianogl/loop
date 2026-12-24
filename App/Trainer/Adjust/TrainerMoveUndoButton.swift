import Insights
import SwiftUI

struct TrainerMoveUndoButton: View {
    let move: TrainerWorkoutMove
    let caption: String
    @State private var adjust: TrainerAdjustEntry?

    var body: some View {
        TrainerUndoLane(caption: caption, action: TrainerAdjustText.undoMove) {
            adjust = TrainerAdjustEntry(day: move.to, chip: .postponeWorkout)
        }
        .dsModal(item: $adjust) { TrainerAdjustView(entry: $0) }
    }
}
