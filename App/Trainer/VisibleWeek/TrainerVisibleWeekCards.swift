import SwiftUI

struct TrainerClosedWeekCard: View {
    let week: TrainerClosedWeek

    var body: some View {
        NavigationLink(value: TrainerRoute.week(week.start.iso)) {
            DSLane(title: TrainerVisibleWeekText.title(week), detail: TrainerVisibleWeekText.detail(week), showsChevron: true)
        }
        .buttonStyle(.cardLink)
    }
}
