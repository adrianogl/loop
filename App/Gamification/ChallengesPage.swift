import Insights
import SwiftUI

struct ChallengesPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ChallengesPageContent(
            subtitle: subtitle, challenge: app.gamification.snapshot?.challenge, weeks: app.gamification.challengeWeeks,
            tally: app.gamification.challengeTally
        )
    }

    private var subtitle: String? {
        let trainer = app.trainer
        guard trainer.hasActivePlan, let plan = trainer.plan, let index = trainer.currentWeekIndex,
              let week = plan.weeks.first(where: { $0.index == index }) else { return nil }
        return GamificationText.challengesHeader(phase: week.phase, weekIndex: index, weekCount: plan.weeks.count)
    }
}
