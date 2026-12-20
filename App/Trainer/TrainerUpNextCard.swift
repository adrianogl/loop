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
                let steps = TrainerText.stepTimeRows(row.workout)
                let headline = TrainerUpNextText.headline(app.trainer.dayLine(row), showsDetail: steps.count <= 1)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(TrainerUpNextText.pill(row.workout.day, today: today)).font(.caption).foregroundStyle(BrandColors.dim)
                        Text(headline.title).font(.title3.weight(.semibold)).foregroundStyle(BrandColors.text)
                        if !headline.caption.isEmpty {
                            Text(headline.caption).font(.footnote).foregroundStyle(BrandColors.dim)
                        }
                    }
                    Spacer(minLength: 6)
                    CardLinkChevron()
                }
                if steps.count > 1 {
                    Divider().overlay(BrandColors.line)
                    VStack(alignment: .leading, spacing: DSSpacing.s2) {
                        ForEach(steps) { step in
                            let parts = TrainerUpNextText.stepParts(step)
                            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                                Text(parts.label).font(.footnote).foregroundStyle(BrandColors.text).lineLimit(1)
                                Spacer(minLength: DSSpacing.s2)
                                Text(parts.value).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit().lineLimit(1)
                            }
                        }
                    }
                }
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
