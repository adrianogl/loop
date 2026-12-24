import Insights
import SwiftUI

struct TrainerLongRestoreButton: View {
    let postpone: TrainerLongPostpone
    @State private var adjust: TrainerAdjustEntry?

    var body: some View {
        TrainerUndoLane(caption: TrainerAdjustText.longMovedCaption(postpone), action: TrainerAdjustText.restoreButton(postpone)) {
            adjust = TrainerAdjustEntry(day: postpone.to, chip: .postponeLong)
        }
        .dsModal(item: $adjust) { TrainerAdjustView(entry: $0) }
    }
}

struct TrainerUndoLane: View {
    let caption: String
    let action: String
    let onTap: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(caption).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: DSSpacing.s2)
            Button(action, action: onTap).buttonStyle(.ds(.text))
        }
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}
