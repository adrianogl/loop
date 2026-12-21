import SwiftUI
import LoopCore

struct TrainerMoveCard: View {
    let day: Day
    let today: Day
    let onMove: () -> Void
    let onReorder: () -> Void

    private typealias T = TrainerAdjustText

    var body: some View {
        DSLaneGroup {
            Button(action: onMove) { DSLane(title: T.moveButton, detail: T.moveFootnote, showsChevron: true) }
                .buttonStyle(.cardLink)
            Button(action: onReorder) { DSLane(title: TrainerReorderText.entry, showsChevron: true) }
                .buttonStyle(.cardLink)
        }
    }
}
