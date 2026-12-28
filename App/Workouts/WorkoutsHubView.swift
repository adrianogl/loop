import LoopCore
import Storage
import SwiftData
import SwiftUI

struct WorkoutsHubView: View {
    @Binding var trainerPath: [TrainerRoute]
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage(WorkoutCalendarConstants.modeKey) private var modeRaw = ""
    @Query private var openedRecords: [ActivityRecord]
    @State private var width: CGFloat = 0
    @State private var choice: TrainerPlanChoice?
    @State private var stackId = 0

    init(trainerPath: Binding<[TrainerRoute]>) {
        _trainerPath = trainerPath
        var opened: Int64 = 0
        if case .workout(let id) = trainerPath.wrappedValue.first { opened = id }
        _openedRecords = Query(filter: #Predicate<ActivityRecord> { $0.activityId == opened })
    }

    private var screen: WorkoutsScreen {
        WorkoutsHubModel.screen(modeRaw: modeRaw, hasPlan: app.trainer.plan != nil, hasTrainerRoute: !trainerPath.isEmpty)
    }

    var body: some View {
        let bar = PlanTopBar(screen: screen, onSelect: select, onRoute: { trainerPath.append($0) })
        if screen == .week {
            let opened = openedInPlan
            NavigationStack(path: pushedPath) {
                TrainerView(header: AnyView(bar), splitWidth: isSplit ? width : nil, chosen: chosen)
            }
            .id(stackId)
            .rootCornersClearance(!pushedPath.wrappedValue.isEmpty)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .onChange(of: opened, initial: true) {
                guard let opened else { return }
                chosen.wrappedValue = opened
                select(.week)
                trainerPath.removeFirst()
                stackId += 1
            }
            .onChange(of: isSplit) { _, isSplit in
                guard !isSplit, week != nil, let route = chosen.wrappedValue else { return }
                choice = nil
                if trainerPath.isEmpty { trainerPath = [route] }
            }
        } else {
            WorkoutMonthView(header: AnyView(bar))
        }
    }

    private var chosen: Binding<TrainerRoute?> {
        Binding {
            TrainerWeekSplitRule.route(choice, today: app.trainer.currentDay)
        } set: { route in
            choice = route.map { TrainerPlanChoice(route: $0, day: app.trainer.currentDay) }
        }
    }

    private var week: Day? { app.trainer.splitWeek }

    private var isSplit: Bool {
        TrainerWeekSplitRule.isSplit(width: width, isRegular: sizeClass == .regular, hasWeek: week != nil)
    }

    private var isPreparing: Bool {
        sizeClass == .regular && (width == 0 || !app.trainer.isLoaded)
    }

    private var openedInPlan: TrainerRoute? {
        let runDay = openedRecords.first.flatMap { Day(iso: WorkoutListModel.row($0).dayIso) }
        guard isSplit, TrainerWeekSplitRule.opensInPlan(trainerPath.first, runDay: runDay, week: week) else { return nil }
        return trainerPath.first
    }

    private var pushedPath: Binding<[TrainerRoute]> {
        Binding {
            if isPreparing { return [] }
            return openedInPlan == nil ? trainerPath : Array(trainerPath.dropFirst())
        } set: { path in
            guard !isPreparing else { return }
            trainerPath = openedInPlan.map { [$0] + path } ?? path
        }
    }

    private func select(_ screen: WorkoutsScreen) {
        modeRaw = WorkoutsHubModel.mode(for: screen).rawValue
    }
}
