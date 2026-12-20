import Insights
import SwiftData
import SwiftUI
import LoopCore

struct EvolutionView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var model: EvolutionModel?
    @SceneStorage(NavigationRestorationConstants.evolutionPathKey) private var pathData = Data()
    @State private var appliedRestoration = false
    @State private var showsChat = false
    @SceneStorage(EvolutionConstants.groupStorageKey) private var selectedGroupTitle = EvolutionConstants.metricGroups.first?.title ?? ""
    @SceneStorage(EvolutionConstants.tabStorageKey) private var storedTab = EvolutionTab.summary.rawValue

    @State private var path: [MetricKind] = []
    @State private var strength = StrengthModel()
    @State private var clock = Date.now

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        DSScreenHeader(title: EvolutionConstants.title) {
                            if let sync = TodayText.syncText(app.syncStatus, isStale: model?.isStale == true || app.isRefreshing, now: clock) {
                                Text(sync).font(.footnote).foregroundStyle(BrandColors.dim)
                            }
                        } trailing: {
                            if let model, model.isLoaded {
                                periodMenu(model)
                            }
                        }
                        .padding(.bottom, DSSpacing.s2)
                        if let model, model.isLoaded, !app.showsSkeleton {
                            content(model)
                        } else if app.showsSkeleton {
                            FirstSyncView()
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
                    if anchor == EvolutionConstants.metricsAnchor {
                        selectedGroupTitle = EvolutionConstants.predictionsGroupTitle
                        storedTab = EvolutionTab.running.rawValue
                    }
                    Task {
                        try? await Task.sleep(for: .milliseconds(600))
                        proxy.scrollTo(anchor, anchor: .top)
                    }
                }
            }
            .background(BrandBackground())
            .toolbarVisibility(sizeClass == .regular ? .hidden : .automatic, for: .navigationBar)
            .dsLargeTitle(EvolutionConstants.title)
            .navigationDestination(for: MetricKind.self) { kind in
                if let model {
                    MetricDetailView(model: MetricDetailModel(kind: kind, period: model.period, planStart: model.planStart, container: app.container, today: model.today))
                }
            }
        }
        .sheet(isPresented: $showsChat) {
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
            storedTab = EvolutionTab.stored(storedTab, opening: path)
        }
        .onChange(of: path) { _, value in pathData = NavigationRestoration.encode(value) }
        .task(id: app.syncStatus) {
            clock = .now
            try? await Task.sleep(for: .seconds(TodayConstants.syncUpdatedNowSeconds))
            clock = .now
        }
        .task(id: app.mfitAccount.revision) {
            await strength.load(container: app.container, client: app.mfitAccount.client, plan: app.trainer.plan, garmin: app.garminAccount.client)
        }
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
        .task(id: EvolutionLoadKey(data: app.dataToken, trainerLoaded: app.trainer.isLoaded, planStart: planStart)) {
            await Task.yield()
            if model == nil {
                model = await EvolutionModel.restored(container: app.container, snapshots: app.snapshots, planStart: planStart)
            }
            if !app.trainer.isLoaded { return }
            let loaded = EvolutionModel(
                container: app.container,
                today: Day.today(),
                period: model?.period ?? EvolutionConstants.defaultPeriod,
                planStart: planStart,
                snapshots: app.snapshots
            )
            await loaded.load()
            guard !Task.isCancelled else { return }
            model = loaded
            await loaded.refreshSentence()
        }
    }

    private var selectedTab: EvolutionTab {
        EvolutionTab.resolved(storedTab, strengthConnected: app.mfitAccount.isSignedIn)
    }

    @ViewBuilder
    private func content(_ model: EvolutionModel) -> some View {
        VStack(alignment: .leading, spacing: TodayConstants.rowSpacing) {
            tabPicker
            switch selectedTab {
            case .summary:
                OverallStateCard(title: model.verdictTitle, sentence: model.overallSentence, indicators: model.indicators) { showsChat = true }
            case .running:
                groupChips(model).id(EvolutionConstants.metricsAnchor)
                groups(model)
                if showsRecords(model) {
                    RecordsCard(records: model.records, now: .now)
                }
                ZoneWeeksCard(weeks: model.zoneWeeks)
                HeatmapCard(columns: model.heatmapColumns)
            case .achievements:
                AchievementsSection(board: app.gamification.snapshot?.board, challenge: app.gamification.snapshot?.challenge, tally: app.gamification.challengeTally)
                    .task(id: app.dataToken) { await app.gamification.refresh(trainer: app.trainer, container: app.container) }
            case .strength:
                row(weights: [1, 1]) {
                    StrengthLoadsCard(model: strength, showsHeader: true)
                    EvolutionStrengthGroupsCard(model: strength)
                }
                EvolutionStrengthFrequencyCard(model: strength)
            }
            Color.clear.frame(height: 1).id(EvolutionConstants.endAnchor)
        }
    }

    private var tabPicker: some View {
        let C = TrainerDayScreenConstants.self
        return HStack(spacing: C.segmentSpacing) {
            ForEach(EvolutionTab.available(strengthConnected: app.mfitAccount.isSignedIn)) { tab in
                tabSegment(tab)
            }
        }
        .padding(C.trackPadding)
        .background(BrandColors.card, in: RoundedRectangle(cornerRadius: C.trackRadius, style: .continuous))
    }

    private func tabSegment(_ tab: EvolutionTab) -> some View {
        let C = TrainerDayScreenConstants.self
        let selected = selectedTab == tab
        return Button { storedTab = tab.rawValue } label: {
            Text(tab.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(selected ? BrandColors.onAccent : BrandColors.text)
                .frame(maxWidth: .infinity, minHeight: C.segmentHeight)
                .background(selected ? BrandColors.accentFill : Color.clear, in: RoundedRectangle(cornerRadius: C.segmentRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var planStart: Day? {
        app.trainer.hasActivePlan ? app.trainer.plan?.weeks.first?.start : nil
    }

    private func chatContext(_ model: EvolutionModel) -> WorkoutChatContext {
        EvolutionChatContextBuilder.context(
            verdictTitle: model.verdictTitle, sentence: model.overallSentence, indicators: model.indicators,
            outlook: model.outlook, countdownDays: model.raceContext.countdownDays,
            cards: Array(model.cardData.values), records: model.records, zoneWeeks: model.zoneWeeks,
            goals: (try? goalSnapshots(context: ModelContext(app.container), today: Day.today())) ?? []
        )
    }

    private func periodMenu(_ model: EvolutionModel) -> some View {
        let C = EvolutionConstants.self
        return Menu {
            Picker(C.periodLabel, selection: Binding(
                get: { model.period },
                set: { period in Task { await model.select(period: period) } }
            )) {
                ForEach(MetricPeriodOption.options(planStart: model.planStart), id: \.period) { option in
                    VStack {
                        Text(option.title)
                        if let subtitle = option.subtitle { Text(subtitle) }
                    }
                    .tag(option.period)
                }
            }
        } label: {
            HStack(spacing: C.periodMenuSpacing) {
                Text(C.periodTitles[model.period] ?? "")
                Image(systemName: C.periodMenuIcon).font(.caption.weight(.semibold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(BrandColors.text)
            .padding(.horizontal, C.periodMenuPadding)
            .frame(minHeight: C.periodMenuHeight)
            .background(BrandColors.card, in: Capsule())
            .overlay(Capsule().strokeBorder(BrandColors.cardBorder))
        }
        .accessibilityLabel(C.periodLabel)
        .accessibilityValue(C.periodTitles[model.period] ?? "")
    }

    @ViewBuilder
    private func groups(_ model: EvolutionModel) -> some View {
        if model.cardData.isEmpty && model.isLoadingCards {
            DSLoadingState(title: EvolutionConstants.loadingCards)
        } else {
            let available = MetricGroup.available(in: model.cardData, loading: model.isLoadingCards)
            if let group = MetricGroup.selected(selectedGroupTitle, in: available) {
                MetricGroupCard(group: group.available(in: model.cardData) ?? group, data: model.cardData, records: model.records)
                    .opacity(model.isLoadingCards ? 0.5 : 1)
            }
        }
    }

    private func showsRecords(_ model: EvolutionModel) -> Bool {
        let available = MetricGroup.available(in: model.cardData, loading: model.isLoadingCards)
        return MetricGroup.selected(selectedGroupTitle, in: available)?.title == EvolutionConstants.predictionsGroupTitle
    }

    private func groupChips(_ model: EvolutionModel) -> some View {
        let available = MetricGroup.available(in: model.cardData, loading: model.isLoadingCards)
        let selected = MetricGroup.selected(selectedGroupTitle, in: available)?.title
        return DSFlowLayout(spacing: EvolutionConstants.groupChipSpacing) {
            ForEach(available) { group in
                DSFilterChip(title: group.title, isSelected: group.title == selected) {
                    selectedGroupTitle = group.title
                }
            }
        }
    }

    @ViewBuilder
    private func row<Content: View>(weights: [Double], @ViewBuilder content: () -> Content) -> some View {
        if sizeClass == .regular {
            ProportionalHStack(weights: weights, spacing: TodayConstants.rowSpacing) { content() }
        } else {
            VStack(spacing: TodayConstants.rowSpacing) { content() }
        }
    }

    private static func initialPath(defaults: UserDefaults = .standard) -> [MetricKind] {
        #if DEBUG
        return defaults.string(forKey: AppConstants.openMetricDefaultsKey).flatMap(MetricKind.init(rawValue:)).map { [$0] } ?? []
        #else
        return []
        #endif
    }

    private static func debugScrollAnchor(defaults: UserDefaults = .standard) -> String? {
        #if DEBUG
        switch defaults.string(forKey: AppConstants.evolutionScrollDefaultsKey) {
        case "destaque": return EvolutionConstants.metricsAnchor
        case .some: return EvolutionConstants.endAnchor
        case .none: return nil
        }
        #else
        return nil
        #endif
    }
}
