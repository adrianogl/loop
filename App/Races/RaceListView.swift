import GarminAPI
import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore

struct RaceListView: View {
    @Environment(AppModel.self) private var app
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var races: [RaceRecord]
    @Query private var goalRecords: [GoalRecord]
    @State private var model: RaceListModel?
    @SceneStorage(NavigationRestorationConstants.racesPathKey) private var pathData = Data()
    @SceneStorage(NavigationRestorationConstants.racesSelectionKey) private var selectionData = Data()
    @State private var showsEditor = false
    @State private var garminPrefill: GarminRaceEvent?
    @State private var goalSheet: GoalSheet?
    @State private var openedDebugRace = false
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var availableWidth: CGFloat = 0

    var embedded = false
    @State private var path: [RaceRoute] = []
    @State private var selection: RaceRoute?
    @State private var appliedRestoration = false

    private func isRestorable(_ route: RaceRoute) -> Bool {
        switch route {
        case .next(let id), .completed(let id): races.contains { $0.id == id }
        }
    }

    private func applyRestoration() {
        guard !appliedRestoration else { return }
        appliedRestoration = true
        path = NavigationRestoration.validPrefix(NavigationRestoration.decodePath(pathData), isValid: isRestorable)
        selection = NavigationRestoration.decodeValue(selectionData).flatMap { isRestorable($0) ? $0 : nil }
    }

    private var signature: [Date] {
        RaceRecordSignature.dates(races: races, goals: goalRecords)
    }

    private var isSplit: Bool {
        sizeClass == .regular && availableWidth >= WorkoutConstants.splitMinWidth
    }

    var body: some View {
        Group {
            if isSplit {
                HStack(spacing: 0) {
                    NavigationStack {
                        listScroll.toolbarVisibility(.hidden, for: .navigationBar)
                    }
                    .frame(width: WorkoutConstants.listWidth)
                    Divider().overlay(BrandColors.line)
                    NavigationStack {
                        if let route = currentRoute {
                            destination(route)
                                .id(route)
                                .navigationDestination(for: Int64.self) { activityId in WorkoutDetailView(activityId: activityId) }
                        } else {
                            Text(RacesConstants.selectRace)
                                .foregroundStyle(BrandColors.dim)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(BrandBackground())
                        }
                    }
                    .rootCornersClearance()
                }
            } else if embedded {
                listScroll
                    .navigationDestination(for: RaceRoute.self) { route in destination(route) }
                    .navigationDestination(for: Int64.self) { activityId in WorkoutDetailView(activityId: activityId) }
            } else {
                NavigationStack(path: $path) {
                    listScroll
                        .navigationDestination(for: RaceRoute.self) { route in destination(route) }
                        .navigationDestination(for: Int64.self) { activityId in WorkoutDetailView(activityId: activityId) }
                }
                .rootCornersClearance(!path.isEmpty)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        .sheet(isPresented: $showsEditor) {
            RaceEditorSheet(raceId: nil)
        }
        .sheet(item: $garminPrefill, onDismiss: { model?.refreshGarmin() }) { event in
            RaceEditorSheet(raceId: nil, prefill: event)
        }
        .sheet(item: $goalSheet) { sheet in
            GoalSheetView(sheet: sheet)
        }
        .onAppear(perform: applyRestoration)
        .onChange(of: path) { _, value in pathData = NavigationRestoration.encode(value) }
        .onChange(of: selection) { _, value in selectionData = value.map { NavigationRestoration.encode($0) } ?? Data() }
        .task(id: signature) {
            await Task.yield()
            if model == nil {
                model = await RaceListModel.restored(container: app.container, snapshots: app.snapshots, onChange: { app.remoteSync.scheduleSync() })
            }
            let loaded = RaceListModel(container: app.container, today: Day.today(), onChange: { app.remoteSync.scheduleSync() }, snapshots: app.snapshots)
            await loaded.load()
            guard !Task.isCancelled else { return }
            model = loaded
            openDebugRaceIfNeeded(loaded)
            await loaded.loadGarmin(client: app.garminAccount.client)
        }
    }

    private var listScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                DSScreenHeader(title: RacesConstants.title) {
                    SyncStatusPill()
                    if model?.isStale == true { RefreshingLabel() }
                } trailing: {
                    addMenu
                }
                if let model, model.isLoaded, !app.showsSkeleton {
                    content(model)
                } else if app.showsSkeleton {
                    FirstSyncView()
                } else {
                    SkeletonCards(heights: SkeletonConstants.racesHeights)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .brandRefreshable { await app.syncNow(.pull) }
        .background(BrandBackground())
        .dsLargeTitle(RacesConstants.title)
    }

    private var currentRoute: RaceRoute? {
        if let selection { return selection }
        if let first = model?.upcoming.first { return .next(first.id) }
        return model?.completed.first.map { .completed($0.id) }
    }

    @ViewBuilder
    private func destination(_ route: RaceRoute) -> some View {
        switch route {
        case .next(let id):
            NextRaceView(raceId: id)
        case .completed(let id):
            if let model, let summary = model.summaries[id] {
                CompletedRaceView(summary: summary, model: model)
            }
        }
    }

    @ViewBuilder
    private func link<Label: View>(_ route: RaceRoute, radius: CGFloat = DSRadius.small, @ViewBuilder label: () -> Label) -> some View {
        if isSplit {
            Button { selection = route } label: {
                label()
                    .background(currentRoute == route ? BrandColors.track : Color.clear, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                    .accessibilityAddTraits(currentRoute == route ? .isSelected : [])
            }
            .buttonStyle(.cardLink)
        } else {
            NavigationLink(value: route) { label() }
                .buttonStyle(.cardLink)
        }
    }

    @ViewBuilder
    private func content(_ model: RaceListModel) -> some View {
        let headline = RacesText.listHeadline(target: model.target, completed: model.completed.count, pending: model.garmin.suggestions.count + model.garmin.changes.count + model.candidates.count)
        DSAnswerHeadline(primary: headline.primary, secondary: headline.secondary)
            .padding(.bottom, DSSpacing.s2)
        if model.upcoming.isEmpty && model.completed.isEmpty && model.candidates.isEmpty {
            Button(RacesConstants.emptyAction) { showsEditor = true }
                .buttonStyle(.ds(.primary))
        }
        if let target = model.target {
            link(.next(target.id), radius: DSRadius.card) {
                RaceTargetCard(target: target, weather: model.targetWeather)
            }
        }
        VStack(alignment: .leading, spacing: 0) {
            if !model.garmin.isEmpty || !model.candidates.isEmpty {
                DSLaneGroup(title: RacesConstants.decideTitle) {
                    if !model.garmin.isEmpty {
                        GarminRaceSuggestionsCard(
                            state: model.garmin,
                            onAdd: { garminPrefill = $0 },
                            onIgnore: { model.ignore($0) },
                            onApply: { change in Task { await model.apply(change) } },
                            onKeep: { model.keep($0) }
                        )
                    }
                    if !model.candidates.isEmpty {
                        RaceCandidatesCard(
                            candidates: model.candidates,
                            onConfirm: { id in Task { await model.confirm(id) } },
                            onDecline: { id in Task { await model.decline(id) } }
                        )
                    }
                }
            }
            let others = model.upcoming.filter { $0.id != model.target?.id }
            if !others.isEmpty {
                DSLaneGroup(title: RacesConstants.upcomingTitle) {
                    ForEach(others) { row in link(.next(row.id)) { RaceLane(row: row) } }
                }
            }
            GoalsListCard(snapshots: model.goals) { goalSheet = $0 }
            if !model.completed.isEmpty {
                DSLaneGroup(title: RacesConstants.completedTitle) {
                    ForEach(model.completed) { row in link(.completed(row.id)) { RaceLane(row: row) } }
                }
            }
        }
    }

    private var addMenu: some View {
        Menu {
            Button(RacesConstants.addRace, systemImage: RacesConstants.addRaceSymbol) { showsEditor = true }
            Button(GoalsConstants.newGoal, systemImage: RacesConstants.addGoalSymbol) { goalSheet = .new }
        } label: {
            Image(systemName: RacesConstants.addSymbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(BrandColors.onAccent)
                .frame(width: DSScreenHeaderConstants.addSize, height: DSScreenHeaderConstants.addSize)
                .background(BrandColors.accentFill, in: Circle())
        }
        .accessibilityLabel(RacesConstants.addMenuLabel)
    }

    private func openDebugRaceIfNeeded(_ model: RaceListModel) {
        #if DEBUG
        guard !openedDebugRace, let target = UserDefaults.standard.string(forKey: AppConstants.openRaceDefaultsKey) else { return }
        openedDebugRace = true
        switch target {
        case "proxima":
            if let first = model.upcoming.first { path = [.next(first.id)]; selection = .next(first.id) }
        case "concluida":
            if let first = model.completed.first { path = [.completed(first.id)]; selection = .completed(first.id) }
        case "nova":
            showsEditor = true
        default:
            break
        }
        #endif
    }
}

private struct RaceLane: View {
    let row: RaceRowData

    var body: some View {
        DSLane(title: row.name, detail: RacesConstants.rowCaption(row), showsChevron: true) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                if row.isPR {
                    Text(RacesConstants.record).font(.caption.weight(.bold)).foregroundStyle(BrandColors.record)
                }
                DSLaneValue(text: row.resultText ?? row.distanceText)
            }
        }
    }
}
