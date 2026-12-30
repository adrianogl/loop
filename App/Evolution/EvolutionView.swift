import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore

struct EvolutionView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var model: EvolutionModel?
    @State private var races: RaceListModel?
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var raceRecords: [RaceRecord]
    @Query private var goalRecords: [GoalRecord]
    @SceneStorage(NavigationRestorationConstants.evolutionPathKey) private var pathData = Data()
    @Environment(\.sidebarPanelShown) private var sidebarPanelShown
    @State private var appliedRestoration = false
    @State private var showsChat = false

    @State private var path: [EvolutionRoute] = []
    @State private var strength = StrengthModel()
    @State private var clock = Date.now

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        if let model, model.isLoaded, !app.showsSkeleton {
                            EvolutionSummaryView(
                                model: model, goals: races?.goals ?? [], plan: app.trainer.hasActivePlan ? app.trainer.shownPlan : nil,
                                board: app.gamification.snapshot?.board, history: app.gamification.historyBoard,
                                challenge: app.gamification.snapshot?.challenge,
                                opensStrength: app.mfitAccount.isSignedIn,
                                onChat: { showsChat = true }
                            )
                            Color.clear.frame(height: 1).id(EvolutionConstants.endAnchor)
                        } else if app.showsSkeleton {
                            DSAnswerHeadline(primary: EvolutionSummaryConstants.firstSyncPrimary, secondary: EvolutionSummaryConstants.firstSyncSecondary)
                            SkeletonCards(heights: SkeletonConstants.evolutionHeights)
                        } else {
                            SkeletonCards(heights: SkeletonConstants.evolutionHeights)
                        }
                    }
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .brandRefreshable { await app.syncNow(.pull) }
                .onChange(of: model?.isLoaded) { _, loaded in
                    guard loaded == true, let anchor = Self.debugScrollAnchor() else { return }
                    Task {
                        try? await Task.sleep(for: .milliseconds(600))
                        proxy.scrollTo(anchor, anchor: .top)
                    }
                }
            }
            .background(BrandBackground())
            .toolbarVisibility(sizeClass == .regular ? .hidden : .automatic, for: .navigationBar)
            .todayTitleBar(EvolutionConstants.title)
            .navigationDestination(for: EvolutionRoute.self) { route in
                if let model {
                    destination(route, model: model)
                } else {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity, maxHeight: .infinity).background(BrandBackground())
                }
            }
        }
        .rootCornersClearance(!path.isEmpty || sidebarPanelShown)
        .dsModal(isPresented: $showsChat) {
            if let model {
                WorkoutChatSheet(activityId: WorkoutChatConstants.evolutionKey, context: chatContext(model), store: .evolution)
                    .presentationSizing(.page)
            }
        }
        .onAppear {
            guard !appliedRestoration else { return }
            appliedRestoration = true
            path = NavigationRestoration.decodePath(pathData)
            let debugPath = Self.initialPath()
            if !debugPath.isEmpty { path = debugPath }
        }
        .onChange(of: path) { _, value in pathData = NavigationRestoration.encode(value) }
        .task(id: app.syncStatus) {
            clock = .now
            try? await Task.sleep(for: .seconds(TodayConstants.syncUpdatedNowSeconds))
            clock = .now
        }
        .task(id: app.mfitAccount.revision) {
            await strength.load(container: app.container, client: app.mfitAccount.client, garmin: app.garminAccount.client)
        }
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
        .task(id: EvolutionRacesKey(data: app.dataToken, records: RaceRecordSignature.dates(races: raceRecords, goals: goalRecords))) {
            await Task.yield()
            if races == nil {
                races = await RaceListModel.restored(container: app.container, snapshots: app.snapshots, onChange: { app.remoteSync.scheduleSync() })
            }
            let loaded = RaceListModel(container: app.container, today: Day.today(), onChange: { app.remoteSync.scheduleSync() }, snapshots: app.snapshots)
            await loaded.load()
            guard !Task.isCancelled else { return }
            races = loaded
            await app.gamification.refresh(trainer: app.trainer, container: app.container)
        }
        .task(id: EvolutionLoadKey(data: app.dataToken, trainerLoaded: app.trainer.isLoaded, planStart: planStart)) {
            await Task.yield()
            if model == nil {
                model = await EvolutionModel.restored(container: app.container, snapshots: app.snapshots, planStart: planStart)
            }
            if !app.trainer.isLoaded { return }
            let loaded = EvolutionModel(
                container: app.container,
                today: Day.today(),
                period: model.flatMap { $0.hasChosenPeriod ? $0.period : nil } ?? MetricPeriodOption.opening,
                planStart: planStart,
                hasChosenPeriod: model?.hasChosenPeriod ?? false,
                snapshots: app.snapshots
            )
            await loaded.load()
            guard !Task.isCancelled else { return }
            model = loaded
            await loaded.refreshSentence()
        }
    }

    @ViewBuilder
    private var header: some View {
        let sync = TodayText.syncText(app.syncStatus, isStale: model?.isStale == true || app.isRefreshing, now: clock)
        DSScreenHeader(title: EvolutionConstants.title) {
            if let sync {
                Text(sync).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        } trailing: {
            if let model, model.isLoaded {
                EvolutionPeriodMenu(model: model)
            }
        }
        .padding(.bottom, DSSpacing.s2)
    }

    @ViewBuilder
    private func destination(_ route: EvolutionRoute, model: EvolutionModel) -> some View {
        switch route {
        case .metric(let kind):
            MetricDetailView(
                model: MetricDetailModel(kind: kind, period: model.period, planStart: model.planStart, container: app.container, today: model.today),
                reference: kind.predictionMeters.map { model.forecastReference(meters: $0, goals: races?.goals ?? []) } ?? ForecastReference()
            )
        case .sameEffort(let topic):
            SameEffortDetailView(
                topic: topic,
                model: SameEffortDetailModel(
                    period: model.overallPeriod, planStart: model.planStart, container: app.container, today: model.today, report: model.sameEffort
                )
            )
        case .raceForecast(let meters):
            RaceForecastView(
                model: RaceForecastModel(meters: meters, period: model.period, planStart: model.planStart, container: app.container, today: model.today),
                reference: model.forecastReference(meters: meters, goals: races?.goals ?? [])
            )
        case .running:
            EvolutionRunningPage(model: model)
        case .achievements:
            EvolutionAchievementsPage(
                board: app.gamification.snapshot?.board, history: app.gamification.historyBoard, challenge: app.gamification.snapshot?.challenge,
                tally: app.gamification.challengeTally
            )
        case .strength:
            EvolutionStrengthPage(model: strength)
        case .challenge:
            if let challenge = app.gamification.snapshot?.challenge { ChallengeDetailView(challenge: challenge, allLinkTally: app.gamification.challengeTally) }
        case .workout(let id):
            WorkoutDetailView(activityId: id)
        case .strengthWorkout(let id):
            StrengthActivityDetailView(activityId: id)
        }
    }

    private var planStart: Day? {
        app.trainer.hasActivePlan ? app.trainer.plan?.weeks.first?.start : nil
    }

    private func chatContext(_ model: EvolutionModel) -> WorkoutChatContext {
        EvolutionChatContextBuilder.context(
            headline: model.headline, indicators: model.indicators,
            outlook: model.outlook, countdownDays: model.raceContext.countdownDays,
            cards: Array(model.cardData.values), records: model.records, zoneWeeks: model.zoneWeeks,
            goals: (try? goalSnapshots(context: ModelContext(app.container), today: Day.today())) ?? [],
            period: model.chatPeriod, today: model.today
        )
    }

    private static func initialPath(defaults: UserDefaults = .standard) -> [EvolutionRoute] {
        #if DEBUG
        if let route = defaults.string(forKey: AppConstants.openMetricDefaultsKey) {
            if let kind = MetricKind(rawValue: route) { return [.metric(kind)] }
            switch route {
            case EvolutionConstants.debugRunningRoute: return [.running]
            case EvolutionConstants.debugAchievementsRoute: return [.achievements]
            case EvolutionConstants.debugStrengthRoute: return [.strength]
            default: return []
            }
        }
        return []
        #else
        return []
        #endif
    }

    private static func debugScrollAnchor(defaults: UserDefaults = .standard) -> String? {
        #if DEBUG
        return defaults.string(forKey: AppConstants.evolutionScrollDefaultsKey) == nil ? nil : EvolutionConstants.endAnchor
        #else
        return nil
        #endif
    }
}
