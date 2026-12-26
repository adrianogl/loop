import LoopCore
import Storage
import SwiftData
import SwiftUI

struct TrainerWeekSplit: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query private var records: [ActivityRecord]
    @State private var selected: TrainerRoute
    @State private var width: CGFloat = 0
    @State private var hidesNavigationBar = false
    @Environment(\.dismiss) private var dismiss
    private let route: TrainerRoute
    private let iso: String?

    private typealias C = TrainerWeekPaneConstants

    init(route: TrainerRoute) {
        self.route = route
        _selected = State(initialValue: route)
        var activity: Int64?
        var day: String?
        switch route {
        case .workout(let id): activity = id
        case .day(let value): day = value
        default: break
        }
        iso = day
        _records = Query(filter: #Predicate<ActivityRecord> { $0.activityId == activity ?? 0 })
    }

    var body: some View {
        let isSplit = sizeClass == .regular && width >= C.splitMinimumWidth && start != nil
        HStack(spacing: 0) {
            if isSplit, let start {
                TrainerWeekPane(start: start, selected: $selected, onBack: hidesNavigationBar ? { dismiss() } : nil).frame(width: C.width)
                Rectangle().fill(BrandColors.line).frame(width: 1).ignoresSafeArea()
            }
            detail.id(selected).frame(maxWidth: .infinity).environment(\.isInWeekSplit, isSplit)
        }
        .onPreferenceChange(TrainerHidesNavigationBarKey.self) { hidesNavigationBar = $0 }
        .toolbarVisibility(hidesNavigationBar ? .hidden : .automatic, for: .navigationBar)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onChange(of: DeepLinkCenter.shared.trainerOpenings) { selected = route }
    }

    private var start: Day? {
        (iso ?? records.first.map { WorkoutListModel.row($0).dayIso }).flatMap(Day.init(iso:))?.weekStart
    }

    @ViewBuilder
    private var detail: some View {
        switch selected {
        case .workout(let id): TrainerWorkoutDestination(activityId: id)
        case .day(let iso): TrainerDayScreen(iso: iso)
        default: EmptyView()
        }
    }
}
