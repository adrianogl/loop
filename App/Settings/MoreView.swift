import LoopCore
import Storage
import SwiftData
import SwiftUI

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Binding var path: NavigationPath
    @Binding var selection: MoreItem
    let openHub: (MoreHubRoute) -> Void
    @Query private var syncStates: [SyncState]
    @AppStorage(BackgroundConstants.noticeEnabledDefaultsKey) private var noticeEnabled = BackgroundConstants.defaultNoticeEnabled
    @AppStorage(BackgroundConstants.noticeMinimumMinutesDefaultsKey) private var noticeMinimumMinutes = BackgroundConstants.defaultMinimumMinutes
    @AppStorage(DetailedNarrativeConstants.enabledKey) private var narrativeEnabled = false
    @State private var year = ProfileYearModel()
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(AppConstants.appearanceDefaultsKey, store: .standard) private var appearance = AppearanceOption.system.rawValue

    private typealias T = MoreText
    private var trainer: TrainerModel { model.trainer }

    var body: some View {
        if sizeClass == .regular {
            HStack(spacing: 0) {
                NavigationStack {
                    itemList.toolbarVisibility(.hidden, for: .navigationBar)
                }
                .frame(width: AppConstants.moreListWidth)
                Divider().overlay(BrandColors.line)
                NavigationStack(path: $path) {
                    MorePageView(item: selection)
                        .moreDestinations()
                }
                .rootCornersClearance()
                .id(selection)
            }
            .onChange(of: selection) { path = NavigationPath() }
        } else {
            NavigationStack(path: $path) {
                MoreHubList(open: openHub)
                    .navigationDestination(for: MoreHubRoute.self) { route in
                        switch route {
                        case .profile: itemList
                        case .courses: CourseListView()
                        }
                    }
                    .navigationDestination(for: MoreItem.self) { MorePageView(item: $0) }
                    .moreDestinations()
            }
        }
    }

    private var itemList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ProfileHeader()
                if let totals = year.totals {
                    ProfileYearSection(year: Day.today().year, totals: totals, sets: year.sets)
                }
                DSSectionTitle(MoreSection.connections.title)
                    .padding(.top, DSLaneConstants.groupTop)
                    .padding(.bottom, DSSpacing.s2)
                connections
                ForEach([MoreSection.settings, .account]) { section in
                    DSLaneGroup(title: section.title, hidesBottomLine: true) {
                        ForEach(section.items) { item in
                            entry(item) {
                                DSLane(title: item.title, value: status(item), color: BrandColors.dim, style: .text, showsChevron: true)
                                    .frame(minHeight: DSLaneConstants.minHeight)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .task { await model.account.refresh() }
        .task(id: syncStates.first?.lastSync) {
            await year.load(container: model.container, today: Day.today())
            let fetch = model.garminAccount.client.map(ProfileYearModel.fetch)
            Task { await year.countSets(today: Day.today(), fetch: fetch) }
        }
        .task { if !trainer.isLoaded { await trainer.load() } }
        .modifier(MoreTitle(regular: sizeClass == .regular))
    }

    @ViewBuilder
    private func entry<Label: View>(_ item: MoreItem, radius: CGFloat = DSRadius.small, @ViewBuilder label: () -> Label) -> some View {
        if sizeClass == .regular {
            Button { selection = item } label: {
                label().background {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(item == selection ? BrandColors.iconTile : Color.clear)
                        .padding(.horizontal, -MoreConstants.selectionOutset)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(item == selection ? .isSelected : [])
        } else {
            NavigationLink(value: item) { label() }
                .buttonStyle(.plain)
        }
    }

    private func isVisible(_ item: MoreItem) -> Bool {
        item != .garmin || model.watchKind?.usesGarmin != false
    }

    private var connections: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: DSSpacing.s2, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: DSSpacing.s2) {
            ForEach(MoreSection.connections.items.filter(isVisible)) { item in
                if let badge = badge(item) {
                    entry(item, radius: DSRadius.medium) { MoreConnectionTile(title: item.title, badge: badge) }
                }
            }
        }
    }

    private func badge(_ item: MoreItem) -> MoreBadge? {
        if item == .claude { return MoreStatus.claudeBadge(hasToken: model.remoteSync.mcpTokenCreatedAt != nil) }
        guard let state = model.moreConnectionState(item) else { return nil }
        let badge = MoreStatus.badge(state)
        guard state == .connected else { return badge }
        switch item {
        case .garmin: return MoreBadge(tone: badge.tone, text: MoreStatus.syncedAt(syncStates.first?.lastSync))
        case .strava where model.strava.status.enabled: return MoreBadge(tone: badge.tone, text: T.stravaSummaryOn)
        default: return badge
        }
    }

    private func status(_ item: MoreItem) -> String {
        switch item {
        case .watch: MoreStatus.watch(kind: model.watchKind, sentWeek: sentWeek)
        case .notice: noticeStatus
        case .week: MoreStatus.lowercasedFirst(WeekStartText.option(model.week.start))
        case .appearance: MoreStatus.lowercasedFirst(AppearanceOption(rawValue: appearance)?.title ?? "")
        case .narrative: narrativeEnabled && model.gemini.hasKey ? T.narrativeOn : T.narrativeOff
        case .account: model.account.sessions.isEmpty ? "" : T.devices(model.account.sessions.count)
        case .about: model.appUpdate.summary.installed
        case .garmin, .strava, .mfit, .claude: ""
        }
    }

    private var sentWeek: String? {
        guard trainer.plan != nil else { return nil }
        let start = trainer.sendWeekStart
        return WeeklyPublishText.weekTitle(index: trainer.weekNumber(of: start), first: start)
    }

    private var noticeStatus: String {
        guard noticeEnabled else { return T.morningNoticeOff }
        let morning = Calendar.current.date(byAdding: .minute, value: noticeMinimumMinutes, to: Calendar.current.startOfDay(for: .now)) ?? .now
        return String(format: T.morningNoticeFormat, morning.formatted(date: .omitted, time: .shortened))
    }

    static func initialItem(defaults: UserDefaults = .standard) -> MoreItem {
        #if DEBUG
        if let item = defaults.string(forKey: AppConstants.openMoreItemDefaultsKey).flatMap(MoreItem.init(rawValue:)) { return item }
        return defaults.bool(forKey: AppConstants.settingsScrollDefaultsKey) ? .account : MoreConstants.defaultItem
        #else
        return MoreConstants.defaultItem
        #endif
    }
}

private struct MoreDestinations: ViewModifier {
    func body(content: Content) -> some View {
        content
            .navigationDestination(for: MorePage.self) { MoreSubpageView(page: $0) }
            .trainerDestinations()
    }
}

extension View {
    func moreDestinations() -> some View {
        modifier(MoreDestinations())
    }
}
