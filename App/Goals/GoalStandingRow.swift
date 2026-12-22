import Insights
import LoopCore
import SwiftUI
import WorkoutAnalysis

struct GoalStandingRow: View {
    let standing: GoalStanding
    let day: Day
    var title: String?
    var showsCountdown = true

    private typealias T = GoalStandingText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.tight) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(title ?? T.title(standing)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Spacer(minLength: DSSpacing.s2)
                if let status = T.status(standing) {
                    Text(status).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent).multilineTextAlignment(.trailing)
                }
            }
            bar
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                if let today = T.today(standing) { Text(today) }
                Spacer(minLength: DSSpacing.s2)
                if showsCountdown, let countdown = T.countdown(standing, today: day) { Text(countdown) }
            }
            .font(.footnote)
            .foregroundStyle(BrandColors.dim)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var bar: some View {
        switch standing.progress {
        case .time(let today?, let target):
            DSGoalBar(today: today, target: target, height: GoalStandingConstants.barHeight)
        case .longRuns(let met, let total) where total > 0:
            DSProgressBar(value: Double(met) / Double(total), height: GoalStandingConstants.barHeight)
        default: EmptyView()
        }
    }
}
