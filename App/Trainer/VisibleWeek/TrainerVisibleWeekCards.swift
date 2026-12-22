import SwiftUI

struct TrainerNextWeekCard: View {
    let notice: TrainerNextWeekNotice

    var body: some View {
        DSLane(title: TrainerVisibleWeekText.title(notice), detail: TrainerVisibleWeekText.detail(notice))
    }
}

struct TrainerClosedWeekCard: View {
    let week: TrainerClosedWeek

    var body: some View {
        NavigationLink(value: TrainerRoute.week(week.start.iso)) {
            DSLane(title: TrainerVisibleWeekText.title(week), detail: TrainerVisibleWeekText.detail(week), showsChevron: true)
        }
        .buttonStyle(.cardLink)
    }
}
