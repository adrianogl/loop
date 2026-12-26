import GarminAPI
import Insights
import MFIT
import Storage
import SwiftData
import SwiftUI
import WorkoutAnalysis
import LoopCore

struct WorkoutMonthView: View {
    var header: AnyView?
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var availableWidth: CGFloat = 0
    @Query(sort: \ActivityRecord.start, order: .reverse) private var records: [ActivityRecord]
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]
    @SceneStorage(NavigationRestorationConstants.workoutsPathKey) private var pathData = Data()
    @SceneStorage(NavigationRestorationConstants.workoutsSelectionKey) private var selectionData = Data()
    @State private var appliedRestoration = false
    @State private var chatCounts: [Int64: Int] = [:]
    @State private var planned: [PlannedWorkout] = []
    @State private var strengthDoneDays: Set<String> = []
    @State private var strengthProgram: MFITProgram?
    @State private var weeksCache = WorkoutWeeksCache()
    @State private var activeGoals: [GoalSnapshot] = []
    @State private var trainerPlanned: [TrainerPlannedStrength] = []
    @State private var calendarMonth = WorkoutCalendarModel.monthStart(Day.today())
    @State private var period = Day.today()...Day.today()

    @State private var path: [WorkoutSelection] = []
    @State private var selection: WorkoutSelection?

    private func isRestorable(_ item: WorkoutSelection) -> Bool {
        guard case .activity(let id) = item else { return true }
        return records.contains { $0.activityId == id }
    }

    private func validated(_ items: [WorkoutSelection]) -> [WorkoutSelection] {
        NavigationRestoration.validPrefix(items, isValid: isRestorable)
    }

    private var isSplit: Bool {
        sizeClass == .regular && availableWidth >= WorkoutConstants.splitMinWidth
    }

    var body: some View {
        let allWeeks = weeksCache.weeks(records: records, goals: activeGoals, races: raceIndex(raceRecords, withStrategies: false))
        let rows = allWeeks.flatMap(\.rows)
        let visibility = WorkoutListModel.visiblePlanned(planned: planned, rows: rows.filter { !$0.isStrength }, from: Day.today().iso)
        let doneDays = strengthDoneDays.union(rows.filter(\.isStrength).map(\.dayIso))
        let upcoming = model.trainer.showsPlannedInMonth ? plannedItems(runs: visibility.visible, doneDays: doneDays) : model.trainer.plannedMonthRows.map(WorkoutPlannedItem.trainer)
        Group {
            if isSplit {
                HStack(spacing: 0) {
                    NavigationStack {
                        list(rows, planned: upcoming)
                    }
                    .frame(width: WorkoutConstants.listWidth)
                    Divider().overlay(BrandColors.line)
                    NavigationStack {
                        if let current = current(rows) {
                            destination(current).id(current)
                        } else {
                            Text(WorkoutConstants.selectWorkout)
                                .foregroundStyle(BrandColors.dim)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(BrandBackground())
                        }
                    }
                    .rootCornersClearance()
                }
            } else {
                NavigationStack(path: $path) {
                    list(rows, planned: upcoming)
                        .navigationDestination(for: WorkoutSelection.self) { item in destination(item) }
                }
                .rootCornersClearance(!path.isEmpty)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        .onAppear(perform: applyRestoration)
        .onChange(of: path) { _, value in pathData = NavigationRestoration.encode(value) }
        .onChange(of: selection) { _, value in selectionData = value.map { NavigationRestoration.encode($0) } ?? Data() }
        .task {
            model.scoreRefresher.refresh()
        }
        .task {
            if !model.trainer.isLoaded { await model.trainer.load() }
        }
        .task(id: records.count) {
            activeGoals = (try? goalSnapshots(context: ModelContext(model.container), today: Day.today())) ?? []
        }
        .task(id: selection) {
            chatCounts = await WorkoutChatStore.shared.questionCounts()
        }
        .task(id: trainerPlannedKey) { refreshTrainerPlanned() }
        .onAppear { refreshTrainerPlanned() }
        .task(id: model.mfitAccount.revision) {
            guard model.mfitAccount.isSignedIn else { strengthDoneDays = []; strengthProgram = nil; return }
            let today = Day.today()
            let store = StrengthProgramStore()
            applyStrength(store.load())
            guard let client = model.mfitAccount.client,
                  let update = try? await StrengthProgramSync.refresh(client: client, today: today, store: store) else { return }
            applyStrength(update.cache)
        }
        .task(id: "\(model.garminAccount.isSignedIn)|\(model.trainer.sendLastDay.iso)") {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: AppConstants.samplePlannedDefaultsKey) {
                planned = PlannedSamples.week(from: Day.today())
                return
            }
            #endif
            guard let client = model.garminAccount.client else { planned = []; return }
            let today = Day.today()
            let last = min(model.trainer.sendLastDay, today.adding(days: WorkoutConstants.plannedMaxDays))
            planned = (try? await PlannedWorkouts.fetch(client: client, from: today.weekStart, through: last, ignoring: TrainerSendStore().settings().ignoredProviders)) ?? []
            dropMissingPlanned()
        }
    }

    private func trainerStrength(_ id: Int64) -> TrainerPlannedStrength? {
        guard id < 0 else { return nil }
        return trainerPlanned.first { $0.workout.id == id }
            ?? model.trainer.plannedStrength(from: Day.today(), days: WorkoutConstants.plannedDays).first { $0.workout.id == id }
    }

    private var plannedEnd: Day {
        WorkoutListModel.plannedEnd(today: Day.today(), mfitEnd: strengthProgram?.end, planEnd: model.trainer.strengthPlan?.end)
    }

    private var trainerPlannedKey: String {
        let sessions = model.trainer.strengthSessions.map { "\($0.id)\($0.group)\($0.minutes)\($0.place)" }.joined(separator: ",")
        return "\(Day.today().iso)|\(plannedEnd.iso)|\(sessions)"
    }

    private func refreshTrainerPlanned() {
        let today = Day.today()
        trainerPlanned = model.trainer.plannedStrength(from: today, days: today.days(until: plannedEnd))
    }

    private func applyRestoration() {
        guard !appliedRestoration else { return }
        appliedRestoration = true
        path = validated(NavigationRestoration.decodePath(pathData))
        selection = NavigationRestoration.decodeValue(selectionData).flatMap { isRestorable($0) ? $0 : nil }
        let debugPath = Self.initialPath()
        guard !debugPath.isEmpty else { return }
        path = debugPath
        selection = debugPath.first
    }

    private func applyStrength(_ cache: StrengthProgramCache) {
        strengthProgram = cache.program
        strengthDoneDays = Set(cache.known.flatMap { $0.completions.map(\.day) })
    }

    private func dropMissingPlanned() {
        let plannedIds = Set(planned.map(\.id))
        let isPresent: (WorkoutSelection) -> Bool = { item in
            guard case .planned(let id) = item else { return true }
            return plannedIds.contains(id)
        }
        let kept = NavigationRestoration.validPrefix(path, isValid: isPresent)
        if kept.count != path.count { path = kept }
        if let current = selection, !isPresent(current) { selection = nil }
    }

    private func current(_ rows: [WorkoutRowData]) -> WorkoutSelection? {
        selection.flatMap { isAvailable($0) ? $0 : nil } ?? rows.first.map { .activity($0.activityId) }
    }

    private func isAvailable(_ item: WorkoutSelection) -> Bool {
        guard case .trainerDay(let iso) = item else { return true }
        return model.trainer.visibleRow(for: iso) != nil
    }

    @ViewBuilder
    private func destination(_ item: WorkoutSelection) -> some View {
        switch item {
        case .activity(let id):
            if records.contains(where: { $0.activityId == id && ActivityTypeKey.isStrength($0.typeKey) }) {
                StrengthActivityDetailView(activityId: id)
            } else {
                WorkoutDetailView(activityId: id)
            }
        case .planned(let id):
            if let plan = planned.first(where: { $0.id == id }) {
                PlannedWorkoutDestination(plan: plan, week: planned)
            }
        case .strength(let id):
            if let trainer = trainerStrength(id) {
                TrainerStrengthWorkoutView(iso: trainer.workout.day, sessionId: trainer.sessionId)
            } else {
                StrengthPlannedDetailView(workoutId: id)
            }
        case .trainerDay(let iso):
            TrainerDayScreen(iso: iso)
        }
    }

    private func plannedItems(runs: [PlannedWorkout], doneDays: Set<String>) -> [WorkoutPlannedItem] {
        let mfit = WorkoutCalendarModel.plannedRange(month: calendarMonth, today: Day.today())
            .map { StrengthSchedule().workouts(strengthProgram, from: $0.lowerBound, through: $0.upperBound) } ?? []
        return WorkoutListModel.plannedItems(runs: runs, strength: mfit + trainerPlanned.map(\.workout), doneStrengthDays: doneDays)
    }

    private func list(_ rows: [WorkoutRowData], planned: [WorkoutPlannedItem]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if let header { header }
                if rows.isEmpty && model.showsSkeleton {
                    FirstSyncView()
                } else {
                    if rows.isEmpty {
                        DSAnswerHeadline(primary: WorkoutLaneConstants.emptyTitle, secondary: WorkoutLaneConstants.emptyText)
                    }
                    monthSection(rows, planned: planned)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .brandRefreshable { await model.syncNow(.pull) }
        .background(BrandBackground())
        .navigationTitle(WorkoutConstants.listTitle)
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func monthSection(_ rows: [WorkoutRowData], planned: [WorkoutPlannedItem]) -> some View {
        let today = Day.today()
        let days = WorkoutCalendarModel.days(rows: rows, planned: planned)
        WorkoutMonthHeader(month: $calendarMonth, kilometers: WorkoutCalendarModel.kilometers(WorkoutCalendarModel.grid(month: calendarMonth), month: calendarMonth, info: days), today: today)
        WorkoutCalendarView(month: calendarMonth, period: $period, days: days, today: today)
            .onChange(of: calendarMonth) { _, month in clearPeriod(month: month) }
        periodSection(WorkoutCalendarModel.rows(rows, in: period), planned: planned.filter { item in Day(iso: item.day).map(period.contains) ?? false }, selected: current(rows), today: today)
    }

    private func periodSection(_ rows: [WorkoutRowData], planned: [WorkoutPlannedItem], selected: WorkoutSelection?, today: Day) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WorkoutPeriodHeader(period: period, summary: WorkoutCalendarModel.summary(rows)) { clearPeriod(month: calendarMonth) }
            ForEach(planned) { item in plannedRow(item, today: today.iso, selected: selected) }
            ForEach(rows) { row in
                link(.activity(row.activityId)) {
                    WorkoutLane(row: row, isSelected: isSplit && selected == .activity(row.activityId), hasChat: (chatCounts[row.activityId] ?? 0) > 0, isNew: model.newActivityIds.contains(row.activityId))
                }
            }
            if rows.isEmpty && planned.isEmpty {
                Text(period.lowerBound == period.upperBound ? WorkoutCalendarConstants.emptyDay : WorkoutCalendarConstants.emptyPeriod)
                    .font(.footnote).foregroundStyle(BrandColors.dim)
                    .frame(maxWidth: .infinity, minHeight: WorkoutLaneConstants.minHeight, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
        }
    }

    private func clearPeriod(month: Day) {
        let day = WorkoutCalendarModel.defaultSelection(month: month, today: Day.today())
        period = day...day
    }

    @ViewBuilder
    private func plannedRow(_ item: WorkoutPlannedItem, today: String, selected: WorkoutSelection?) -> some View {
        switch item {
        case .run(let plan):
            link(.planned(plan.id)) {
                PlannedLane(item: item, isToday: plan.day == today, isSelected: selected == .planned(plan.id), fallback: model.trainer.easyPaceBand)
            }
        case .strength(let workout):
            link(.strength(workout.id)) {
                PlannedLane(item: item, isToday: workout.day == today, isSelected: selected == .strength(workout.id))
            }
        case .trainer(let row):
            link(.trainerDay(row.id)) {
                PlannedLane(item: item, isToday: item.day == today, isSelected: selected == .trainerDay(row.id))
            }
        }
    }

    @ViewBuilder
    private func link<Label: View>(_ item: WorkoutSelection, @ViewBuilder label: () -> Label) -> some View {
        if isSplit {
            Button { selection = item } label: { label() }
                .buttonStyle(.cardLink)
        } else {
            NavigationLink(value: item) { label() }
                .buttonStyle(.cardLink)
        }
    }

    private static func initialPath(defaults: UserDefaults = .standard) -> [WorkoutSelection] {
        #if DEBUG
        if let planId = defaults.object(forKey: AppConstants.openPlannedDefaultsKey).flatMap({ "\($0)" }).flatMap(Int64.init) {
            return [.planned(planId)]
        }
        let activityId = defaults.object(forKey: AppConstants.openActivityDefaultsKey).flatMap { "\($0)" }.flatMap(Int64.init)
        return activityId.map { [.activity($0)] } ?? []
        #else
        return []
        #endif
    }
}
