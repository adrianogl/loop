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
        (races.map(\.updatedAt) + goalRecords.map(\.updatedAt)).sorted()
    }

    private var isSplit: Bool {
        sizeClass == .regular && availableWidth >= WorkoutConstants.splitMinWidth
    }

    var body: some View {
        Group {
            if isSplit {
                HStack(spacing: 0) {
                    listScroll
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
    private func link<Label: View>(_ route: RaceRoute, @ViewBuilder label: () -> Label) -> some View {
        if isSplit {
            Button { selection = route } label: {
                label()
                    .overlay {
                        if currentRoute == route {
                            RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous)
                                .strokeBorder(BrandColors.accentFill, lineWidth: 2)
                        }
                    }
            }
            .buttonStyle(.cardLink)
        } else {
            NavigationLink(value: route) { label() }
                .buttonStyle(.cardLink)
        }
    }

    @ViewBuilder
    private func footerLink(_ route: RaceRoute) -> some View {
        if isSplit {
            Button { selection = route } label: { CardLinkFooter(title: CardLinkConstants.race) }
                .buttonStyle(.cardLink)
        } else {
            NavigationLink(value: route) { CardLinkFooter(title: CardLinkConstants.race) }
                .buttonStyle(.cardLink)
        }
    }

    @ViewBuilder
    private func content(_ model: RaceListModel) -> some View {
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
        if model.upcoming.isEmpty && model.completed.isEmpty && model.candidates.isEmpty {
            DSEmptyState(symbol: "flag.checkered", title: RacesConstants.emptyTitle, text: RacesConstants.emptyList, actionTitle: RacesConstants.emptyAction) {
                showsEditor = true
            }
            .brandCard()
        }
        if let target = model.target {
            RaceTargetCard(target: target, weather: model.targetWeather) {
                footerLink(.next(target.id))
            }
            .overlay {
                if isSplit && currentRoute == .next(target.id) {
                    RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous)
                        .strokeBorder(BrandColors.accentFill, lineWidth: 2)
                }
            }
        }
        let others = model.upcoming.filter { $0.id != model.target?.id }
        if !others.isEmpty {
            DSSectionTitle(RacesConstants.upcomingTitle).padding(.top, DSSpacing.sectionTop).padding(.bottom, DSSpacing.sectionBottom)
            rowList(others, route: { .next($0) })
        }
        DSSectionTitle(RacesConstants.goalsTitle)
        .padding(.top, DSSpacing.sectionTop)
        .padding(.bottom, DSSpacing.sectionBottom)
        GoalsListCard(snapshots: model.goals) { goalSheet = $0 }
        if !model.completed.isEmpty {
            DSSectionTitle(RacesConstants.completedTitle).padding(.top, DSSpacing.sectionTop).padding(.bottom, DSSpacing.sectionBottom)
            rowList(model.completed, route: { .completed($0) })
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

    private func rowList(_ rows: [RaceRowData], route: @escaping (UUID) -> RaceRoute) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Rectangle().fill(BrandColors.line).frame(height: 1)
                }
                link(route(row.id)) { RaceRow(row: row) }
            }
        }
        .padding(.horizontal, BrandConstants.cardPadding)
        .padding(.vertical, RacesConstants.listVerticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.card, in: RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous).strokeBorder(BrandColors.cardBorder, lineWidth: 1))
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

private struct RaceRow: View {
    let row: RaceRowData

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.name).font(.headline).foregroundStyle(BrandColors.text).lineLimit(1)
                Text(RacesConstants.rowCaption(row))
                    .font(.subheadline)
                    .foregroundStyle(row.isUpcoming ? BrandColors.raceText : BrandColors.dim)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                if let result = row.resultText {
                    Text(result).font(BrandFonts.number(17)).foregroundStyle(BrandColors.text).fixedSize()
                    Text(row.distanceText).font(.caption).foregroundStyle(BrandColors.dim).fixedSize()
                } else {
                    Text(row.distanceText).font(BrandFonts.number(17)).foregroundStyle(BrandColors.text).fixedSize()
                }
            }
            CardLinkChevron()
        }
        .padding(.vertical, RacesConstants.rowVerticalPadding)
        .contentShape(Rectangle())
    }
}
