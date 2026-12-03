import Insights
import SwiftUI

struct TrainerMoveUndoButton: View {
    let move: TrainerWorkoutMove
    @State private var adjust: TrainerAdjustEntry?

    var body: some View {
        Button(TrainerAdjustText.undoMove) {
            adjust = TrainerAdjustEntry(day: move.to, chip: .postponeWorkout)
        }
        .buttonStyle(.ds(.text))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .sheet(item: $adjust) { TrainerAdjustView(entry: $0) }
    }
}
