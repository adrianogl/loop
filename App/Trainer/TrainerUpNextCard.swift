import Insights
import SwiftUI
import TrainingCore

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
                HStack(alignment: .firstTextBaseline) {
                    Text(C.title)
                        .font(.caption.weight(.semibold))
                        .tracking(1)
                        .textCase(.uppercase)
                        .foregroundStyle(BrandColors.accent)
                    Spacer(minLength: 6)
                    Text(TrainerUpNextText.when(row.workout.day, today: today))
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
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
                CardLinkFooter(title: CardLinkConstants.details)
            }
            .padding(BrandConstants.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandColors.accentGlow, in: shape)
            .containerShape(shape)
            .overlay { shape.strokeBorder(BrandColors.accent.opacity(C.accentStrokeOpacity), lineWidth: 1) }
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
