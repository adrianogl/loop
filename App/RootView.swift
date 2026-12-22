import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @SceneStorage(NavigationRestorationConstants.sectionKey) private var sectionRaw = AppSection.today.rawValue
    @SceneStorage(NavigationRestorationConstants.todayPathKey) private var todayPathData = Data()
    @State private var appliedRestoration = false
    @State private var section = AppSection.today
    @State private var todayPath: [TodayRoute] = []
    @SceneStorage(SidebarConstants.openKey) private var sidebarOpen = true
    @State private var drawerOpen = false
    @State private var tabCustomization = TabViewCustomization()
    @State private var trainerPath: [TrainerRoute] = []
    @State private var morePath = NavigationPath()
    @State private var moreSelection = MoreView.initialItem()

    var body: some View {
        GeometryReader { proxy in
            shell(width: proxy.size.width)
        }
        .environment(\.planZones, model.trainer.planZones)
        .environment(\.calendar, model.week.start.calendar)
        .onAppear { applyRestoration() }
        .fullScreenCover(isPresented: Binding(get: { model.watchKind == nil }, set: { _ in })) {
            WatchChoiceView { model.chooseWatch($0) }
        }
        .onChange(of: sizeClass) { _, _ in
            morePath = NavigationPath()
            drawerOpen = false
        }
        .onChange(of: section) { _, value in sectionRaw = value.rawValue }
        .onChange(of: todayPath) { _, value in todayPathData = NavigationRestoration.encode(value) }
        .task(id: model.account.token) {
            await model.garminAccount.adoptAccountSession()
        }
        .task(id: model.account.token) {
            await model.strava.refreshStatus()
        }
        .task(id: model.account.token) {
            await model.profilePhoto.refresh()
        }
        .onOpenURL { url in
            if WatchLink.shared.handles(url) { return }
            if model.strava.handles(url) {
                Task { await model.strava.refreshStatus() }
                return
            }
            DeepLinkCenter.shared.open(url)
        }
        .onChange(of: DeepLinkCenter.shared.pending, initial: true) { _, _ in follow() }
    }

    private var isRegular: Bool { sizeClass == .regular }

    private var panelShown: Bool { isRegular ? sidebarOpen : drawerOpen }

    private func shell(width: CGFloat) -> some View {
        let pushes = width >= SidebarConstants.pushMinWidth
        return ZStack(alignment: .leading) {
            BrandColors.background.ignoresSafeArea()
            tabView
                .padding(.leading, panelShown && pushes ? SidebarConstants.panelWidth + SidebarConstants.panelInset : 0)
            if panelShown && !pushes {
                Color.black.opacity(SidebarConstants.scrimOpacity)
                    .ignoresSafeArea()
                    .onTapGesture { setSidebar(false) }
                    .simultaneousGesture(closeDrag, isEnabled: !isRegular)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
            if panelShown {
                SidebarPanel(section: panelSection, close: { setSidebar(false) }, open: openFromPanel)
                    .highPriorityGesture(closeDrag, isEnabled: !isRegular)
                    .accessibilityAddTraits(isRegular ? [] : .isModal)
                    .accessibilityAction(.escape) { setSidebar(false) }
                    .onChange(of: section) { if !pushes { setSidebar(false) } }
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
    }

    private func setSidebar(_ open: Bool) {
        withAnimation(reduceMotion ? nil : .smooth) {
            if isRegular { sidebarOpen = open } else { drawerOpen = open }
        }
    }

    private var panelSection: Binding<AppSection> {
        Binding(get: { section }, set: { value in
            section = value
            if !isRegular { setSidebar(false) }
        })
    }

    private var closeDrag: some Gesture {
        DragGesture(minimumDistance: SidebarConstants.closeDragDistance).onEnded { value in
            if value.translation.width < -abs(value.translation.height) { setSidebar(false) }
        }
    }

    private func openFromPanel(_ url: String) {
        openShortcut(url)
        if !isRegular { setSidebar(false) }
    }

    private var tabView: some View {
        TabView(selection: $section) {
            ForEach(AppConstants.compactTabs) { item in
                Tab(value: item) {
                    screen(for: item).toolbarVisibility(panelShown ? .hidden : .automatic, for: .tabBar)
                } label: {
                    tabLabel(item)
                }
                .customizationID(item.rawValue)
                .customizationBehavior(.disabled, for: .sidebar, .tabBar)
                .defaultVisibility(item == .more && isRegular ? .hidden : .automatic, for: .sidebar, .tabBar)
            }
        }
        .environment(\.sidebarPanelShown, isRegular && panelShown)
        .tabViewStyle(.tabBarOnly)
        .tabViewCustomization($tabCustomization)
        .overlay(alignment: .top) {
            if isRegular {
                RootTopCorners(
                    showsToggle: !sidebarOpen,
                    showsWordmark: !sidebarOpen,
                    showsProfile: section != .more,
                    openPanel: { setSidebar(true) },
                    openProfile: { section = .more }
                )
            }
        }
        .gesture(SidebarEdgeGesture(isEnabled: !isRegular && !drawerOpen) { setSidebar(true) })
        .tabBarMinimizeBehavior(.onScrollDown)
        .sensoryFeedback(.success, trigger: model.trainer.successPulse)
        .sensoryFeedback(.error, trigger: model.trainer.failurePulse)
        .modifier(UpNextAccessoryModifier(upNext: section == .today || isRegular || drawerOpen ? nil : model.trainer.upNext, today: model.trainer.currentDay, open: openUpNext))
    }

    @ViewBuilder
    private func tabLabel(_ item: AppSection) -> some View {
        if item == .more {
            Label {
                Text(item.title)
            } icon: {
                Image(uiImage: ProfilePhoto.tabIcon(
                    photo: model.profilePhoto.image,
                    initials: MoreStatus.initials(model.account.user?.name),
                    attention: model.moreNeedsAttention,
                    traits: UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
                ))
                .renderingMode(.original)
            }
        } else {
            Label(item.title, systemImage: item.systemImage)
                .symbolEffect(.bounce, options: .nonRepeating, isActive: !reduceMotion && section == item)
        }
    }

    private func openUpNext(_ row: TrainerDayRow) {
        guard let url = URL(string: DeepLink.trainerDayURL(row.id)) else { return }
        DeepLinkCenter.shared.open(url)
    }

    private func openShortcut(_ url: String) {
        guard let url = URL(string: url) else { return }
        DeepLinkCenter.shared.open(url)
    }

    @ViewBuilder
    private func screen(for item: AppSection) -> some View {
        switch item {
        case .today: TodayView(path: $todayPath) { open(.more) }.id(model.week.start)
        case .evolution: EvolutionView().id(model.week.start)
        case .races: RaceListView().id(model.week.start)
        case .workouts, .trainer: WorkoutsHubView(trainerPath: $trainerPath).id(model.week.start)
        case .more: MoreView(path: $morePath, selection: $moreSelection)
        }
    }

    private func applyRestoration() {
        guard !appliedRestoration else { return }
        appliedRestoration = true
        let context = ModelContext(model.container)
        section = NavigationRestoration.section(sectionRaw, allowed: AppConstants.compactTabs)
        todayPath = NavigationRestoration.validPrefix(NavigationRestoration.decodePath(todayPathData)) { (route: TodayRoute) in
            if case .workout(let id) = route { return NavigationRestoration.hasActivity(id, in: context) }
            if case .planned = route { return false }
            return true
        }
        if let override = AppSection.debugOverride() {
            section = override
        }
        let debugPath = Self.initialTodayPath()
        if !debugPath.isEmpty { todayPath = debugPath }
    }

    private func follow() {
        applyRestoration()
        guard let link = DeepLinkCenter.shared.pending else { return }
        drawerOpen = false
        open(link.section)
        switch link {
        case .readiness:
            todayPath = [.readiness]
        case .section(.today):
            todayPath = []
        case .more(let item):
            moreSelection = item
            morePath = isRegular ? NavigationPath() : NavigationPath([item])
        case .trainer, .workout, .section:
            break
        }
        if link == .section(.trainer) {
            UserDefaults.standard.set(WorkoutListMode.week.rawValue, forKey: WorkoutCalendarConstants.modeKey)
        }
        if let routes = link.trainerPath { trainerPath = routes }
        _ = DeepLinkCenter.shared.take()
    }

    private func open(_ target: AppSection) {
        section = target
    }

    private static func initialTodayPath(defaults: UserDefaults = .standard) -> [TodayRoute] {
        #if DEBUG
        return defaults.string(forKey: AppConstants.openTodayDefaultsKey) == "prontidao" ? [.readiness] : []
        #else
        return []
        #endif
    }
}
