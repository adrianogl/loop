import Insights
import SwiftUI
import LoopCore

struct TrainerUpNextCard: View {
    let upNext: TrainerUpNext
    let today: Day
    @Environment(AppModel.self) private var app

    private typealias C = TrainerUpNextConstants

    var body: some View {
        let row = upNext.next
        let shape = RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous)
        NavigationLink(value: TrainerRoute.day(row.id)) {
            VStack(alignment: .leading, spacing: C.cardSpacing) {
                HStack(alignment: .center) {
                    Text(TrainerUpNextText.pill(row.workout.day, today: today))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandColors.onAccent)
                        .padding(.horizontal, C.pillHorizontalPadding)
                        .padding(.vertical, C.pillVerticalPadding)
                        .background(BrandColors.accentFill, in: Capsule())
                    Spacer(minLength: 6)
                    CardLinkChevron()
                }
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(TrainerConstants.color(for: row.workout.kind))
                        .frame(width: C.barWidth)
                        .frame(maxHeight: .infinity)
                    VStack(alignment: .leading, spacing: 2) {
                        TrainerDayLineView(line: app.trainer.dayLine(row), titleFont: .title3)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                let steps = TrainerText.stepTimeRows(row.workout)
                if steps.count > 1 { TrainerStepTimeList(rows: steps) }
                if let following = upNext.following {
                    Text(TrainerUpNextText.following(following))
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                }
            }
            .padding(BrandConstants.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandColors.card, in: shape)
            .containerShape(shape)
            .overlay { shape.strokeBorder(BrandColors.line, lineWidth: 1) }
            .contentShape(shape)
        }
        .buttonStyle(.cardLink)
    }
}

struct TrainerNextPill: View {
    var body: some View {
        Text(TrainerUpNextConstants.nextPill)
            .font(.caption.weight(.bold))
            .foregroundStyle(BrandColors.onAccent)
            .padding(.horizontal, TrainerUpNextConstants.pillHorizontalPadding)
            .padding(.vertical, TrainerUpNextConstants.pillVerticalPadding)
            .background(BrandColors.accent, in: Capsule())
    }
}
