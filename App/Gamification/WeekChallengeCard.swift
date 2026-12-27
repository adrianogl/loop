import Insights
import SwiftUI

struct WeekChallengeCard: View {
    let challenge: PhaseChallenge

    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            Text(T.challengeThisWeekTitle).font(.footnote).foregroundStyle(BrandColors.dim)
            Text(T.challengeGoal(challenge))
                .font(.headline)
                .foregroundStyle(BrandColors.text)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            days {
                ForEach(challenge.ticks) { tick in
                    Text(T.challengeDay(tick, count: challenge.ticks.count))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(color(tick.state))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, C.tickPadding)
                        .background(background(tick.state), in: .dsInner)
                        .accessibilityLabel(T.challengeDayLabel(tick))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard(fillsHeight: true)
        .accessibilityElement(children: .combine)
    }

    private var days: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: DSSpacing.s2)) : AnyLayout(HStackLayout(spacing: DSSpacing.s2))
    }

    private func color(_ state: PhaseChallengeTickState) -> Color {
        switch state {
        case .done: BrandColors.ready
        case .failed: BrandColors.danger
        case .pending: BrandColors.dim
        }
    }

    private func background(_ state: PhaseChallengeTickState) -> Color {
        switch state {
        case .done: BrandColors.accentFill.opacity(C.tickDoneOpacity)
        case .failed: BrandColors.danger.opacity(C.tickFailedOpacity)
        case .pending: BrandColors.iconTile
        }
    }
}
