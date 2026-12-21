import SwiftUI

struct TrainerPublishTimeLanes: View {
    @Environment(AppModel.self) private var app
    @State private var publishMinutes = WeeklyPublishStore().publishMinutes

    private typealias T = TrainerPlanScreenText

    var body: some View {
        DSLaneGroup(title: T.publishSection) {
            DSLane(title: T.publishFrom) {
                DatePicker(T.publishFrom, selection: publishTime, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(BrandColors.accent)
                    .dsLaneControlAlignment()
            }
        }
        Text(T.publishFooter).font(.footnote).foregroundStyle(BrandColors.dim)
    }

    private var publishTime: Binding<Date> {
        Binding {
            Calendar.current.date(byAdding: .minute, value: publishMinutes, to: Calendar.current.startOfDay(for: .now)) ?? .now
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            let minutes = (components.hour ?? 0) * WeeklyPublishConstants.minutesPerHour + (components.minute ?? 0)
            WeeklyPublishStore(defaults: app.trainer.defaults).setPublishMinutes(minutes)
            publishMinutes = minutes
            app.remoteSync.scheduleSync()
        }
    }
}
