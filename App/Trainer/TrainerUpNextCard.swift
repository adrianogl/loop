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
        NavigationLink(value: TrainerRoute.day(row.id)) {
            VStack(alignment: .leading, spacing: C.cardSpacing) {
                let steps = TrainerText.stepTimeRows(row.workout)
                let headline = TrainerUpNextText.headline(app.trainer.dayLine(row), showsDetail: steps.count <= 1)
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(headline.title).font(.headline).foregroundStyle(BrandColors.text)
                    Spacer(minLength: DSSpacing.s2)
                    Text(TrainerUpNextText.relativeDay(row.workout.day, today: today)).font(.caption).foregroundStyle(BrandColors.dim)
                    CardLinkChevron()
                }
                if steps.count > 1 {
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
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
                let caption = TrainerUpNextText.caption(headline.caption, following: upNext.following)
                if !caption.isEmpty {
                    Text(caption).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            .brandCard()
            .contentShape(RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous))
        }
        .buttonStyle(.cardLink)
    }
}
