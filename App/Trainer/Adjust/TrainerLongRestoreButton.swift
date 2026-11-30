import Insights
import SwiftUI

struct TrainerLongRestoreButton: View {
    let postpone: TrainerLongPostpone
    @State private var adjust: TrainerAdjustEntry?

    var body: some View {
        Button(TrainerAdjustText.restoreButton(postpone)) {
            adjust = TrainerAdjustEntry(day: postpone.to, chip: .postponeLong)
        }
        .buttonStyle(.ds(.text))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .sheet(item: $adjust) { TrainerAdjustView(entry: $0) }
    }
}
