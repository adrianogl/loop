import Insights
import SwiftUI

struct TrainerClosedWeekCard: View {
    let week: TrainerClosedWeek
    var partial: TrainerCyclePartial?

    var body: some View {
        NavigationLink(value: TrainerRoute.week(week.start.iso)) {
            DSLane(title: TrainerVisibleWeekText.title(week), detail: TrainerVisibleWeekText.detail(week) + (partial.map(TrainerCyclePartialText.cardLine) ?? ""), showsChevron: true)
        }
        .buttonStyle(.cardLink)
    }
}
