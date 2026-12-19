import Insights
import LoopCore
import SwiftUI

struct TrainerUpNextAccessory: View {
    let upNext: TrainerUpNext
    let today: Day
    let open: (TrainerDayRow) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    private typealias C = TrainerUpNextConstants

    var body: some View {
        let row = upNext.next
        Button { open(row) } label: {
            HStack(spacing: C.accessorySpacing) {
                Image(systemName: C.accessorySymbol)
                    .foregroundStyle(BrandColors.accent)
                Text(text(row))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, C.accessoryHorizontalPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(C.accessoryHint)
    }

    private func text(_ row: TrainerDayRow) -> String {
        if placement == .inline {
            return TrainerUpNextText.accessoryInline(row.workout, today: today)
        }
        return TrainerUpNextText.accessoryExpanded(app.trainer.dayLine(row), day: row.workout.day, today: today)
    }
}
