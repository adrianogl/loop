import Storage
import SwiftData
import SwiftUI

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Binding var path: NavigationPath
    @Binding var selection: MoreItem
    @Query private var syncStates: [SyncState]
    @AppStorage(BackgroundConstants.noticeEnabledDefaultsKey) private var noticeEnabled = BackgroundConstants.defaultNoticeEnabled
    @AppStorage(WorkoutNoticeConstants.enabledKey) private var workoutNoticeEnabled = WorkoutNoticeConstants.defaultEnabled
    @AppStorage(BackgroundConstants.noticeMinimumMinutesDefaultsKey) private var noticeMinimumMinutes = BackgroundConstants.defaultMinimumMinutes
    @AppStorage(AppConstants.appearanceDefaultsKey, store: .standard) private var appearance = AppearanceOption.system.rawValue
    @AppStorage(AccentThemeConstants.defaultsKey, store: .standard) private var accentTheme = AccentTheme.pista.rawValue

    private typealias T = MoreText
    private var trainer: TrainerModel { model.trainer }

    var body: some View {
        if sizeClass == .regular {
            HStack(spacing: 0) {
                itemList
                    .frame(width: AppConstants.moreListWidth)
                Divider().overlay(BrandColors.line)
                NavigationStack(path: $path) {
                    MorePageView(item: selection)
                        .moreDestinations()
                }
                .id(selection)
            }
            .onChange(of: selection) { path = NavigationPath() }
        } else {
            NavigationStack(path: $path) {
                itemList
                    .navigationDestination(for: MoreItem.self) { MorePageView(item: $0) }
                    .moreDestinations()
            }
        }
    }

    private var itemList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                entry(.account) { MoreAccountHeader(user: model.account.user, detail: accountDetail) }
                ForEach(MoreSection.allCases) { section in
                    DSLaneGroup(title: section.title) {
                        ForEach(section.items.filter(isVisible)) { item in
                            entry(item) { lane(item) }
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
        .task { if !trainer.isLoaded { await trainer.load() } }
        .modifier(MoreTitle(regular: sizeClass == .regular))
    }

    @ViewBuilder
    private func entry<Label: View>(_ item: MoreItem, @ViewBuilder label: () -> Label) -> some View {
        if sizeClass == .regular {
            Button { selection = item } label: {
                label().background(item == selection ? BrandColors.track : Color.clear, in: .rect(cornerRadius: DSRadius.small))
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

    @ViewBuilder
    private func lane(_ item: MoreItem) -> some View {
        if let badge = badge(item) {
            DSLane(title: item.title, detail: connectionDetail(item), showsChevron: true) {
                DSStateBadge(tone: badge.tone, text: badge.text)
            }
        } else {
            DSLane(title: item.title, detail: status(item), showsChevron: true)
        }
    }

    private func badge(_ item: MoreItem) -> MoreBadge? {
        if item == .claude { return MoreStatus.claudeBadge(hasToken: model.remoteSync.mcpTokenCreatedAt != nil) }
        return model.moreConnectionState(item).map(MoreStatus.badge)
    }

    private func connectionDetail(_ item: MoreItem) -> String? {
        switch item {
        case .garmin: garminStatus
        case .strava: model.strava.status.connected && model.strava.status.enabled ? T.stravaSummaryOn : nil
        default: nil
        }
    }

    private var accountDetail: String? {
        MoreStatus.account(syncTitle: model.remoteSync.isEnabled ? T.synced : nil, devices: model.account.sessions.count, admin: model.account.user?.isAdmin == true)
    }

    private func status(_ item: MoreItem) -> String {
        switch item {
        case .run: MoreStatus.run(plan: trainer.plan, weekIndex: trainer.currentWeekIndex, ended: trainer.cycleEnded)
        case .strength: MoreStatus.strength(plan: trainer.strengthPlan, ended: trainer.isStrengthPlanEnded, sessions: trainer.strengthSessions)
        case .courses: MoreStatus.courses(trainer.courseLibrary)
        case .history: MoreStatus.history(historySummary)
        case .watch: MoreStatus.watch(kind: model.watchKind, onWatch: onWatchTitle)
        case .garmin: garminStatus
        case .mfit: model.mfitAccount.isSignedIn ? MFITAccountConstants.statusConnected : MFITAccountConstants.statusDisconnected
        case .strava: model.strava.status.connected ? (model.strava.status.enabled ? StravaConstants.statusConnectedWithSummary : StravaConstants.statusConnected) : StravaConstants.statusDisconnected
        case .claude: model.remoteSync.mcpTokenCreatedAt == nil ? T.tokenMissing : T.tokenActive
        case .account: accountDetail ?? AccountConstants.accountTitle
        case .notice: noticeStatus
        case .appearance: [AppearanceOption(rawValue: appearance)?.title ?? "", AccentTheme.stored(accentTheme).title].joined(separator: T.separator)
        case .week: WeekStartText.option(model.week.start)
        case .about: MoreStatus.about(version: model.appUpdate.summary.installed, build: AppBuildInfo().build)
        }
    }

    private var historySummary: TrainerPlanHistorySummary {
        TrainerPlanSummary.history(
            versions: trainer.plan?.versions ?? [], weekStart: trainer.currentDay.weekStart,
            hasCycleAnalysis: trainer.cycleReview != nil, previousCycles: trainer.cycleSummaries.count
        )
    }

    private var onWatchTitle: String? {
        guard trainer.plan != nil else { return nil }
        let start = trainer.sendWeekStart
        return WeeklyPublishText.onWatchTitle(index: trainer.weekIndex(of: start), first: start)
    }

    private var noticeStatus: String {
        let morning = Calendar.current.date(byAdding: .minute, value: noticeMinimumMinutes, to: Calendar.current.startOfDay(for: .now)) ?? .now
        return [
            noticeEnabled ? String(format: T.morningNoticeFormat, morning.formatted(date: .omitted, time: .shortened)) : T.morningNoticeOff,
            workoutNoticeEnabled ? T.workoutNoticeOn : T.workoutNoticeOff,
        ].joined(separator: T.separator)
    }

    private var garminStatus: String {
        guard let date = syncStates.first?.lastSync else {
            return model.garminConnected ? GarminAccountConstants.statusConnected : GarminAccountConstants.statusDisconnected
        }
        let locale = WorkoutConstants.locale
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(locale))
        guard !Calendar.current.isDateInToday(date) else { return String(format: GarminAccountConstants.syncedTodayFormat, time) }
        let day = date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(locale))
        return String(format: GarminAccountConstants.syncedFormat, "\(day), \(time)")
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
