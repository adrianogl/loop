import SwiftUI
import TrainingCore

struct TrainerMoveCard: View {
    let day: Day
    let today: Day
    let onMove: () -> Void
    let onReorder: () -> Void

    private typealias T = TrainerAdjustText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(T.moveQuestion(day, today: today)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            Button(T.moveButton, action: onMove)
                .buttonStyle(.ds(.secondary))
            Button(TrainerReorderText.entry, action: onReorder)
                .buttonStyle(.ds(.text))
            Text(T.moveFootnote).font(.footnote).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}
