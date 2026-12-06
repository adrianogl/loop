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
        List {
            if let url = model.appUpdate.loopURL {
                Section {
                    LoopMoreRow(url: url)
                        .listRowBackground(BrandColors.card)
                } header: {
                    sectionHeader(LoopNoticeText.label, first: true)
                }
            }
            ForEach(MoreSection.allCases) { section in
                Section {
                    ForEach(section.items.filter(isVisible)) { item in
                        if sizeClass == .regular {
                            Button { selection = item } label: { itemRow(item) }
                                .buttonStyle(.plain)
                                .listRowBackground(item == selection ? BrandColors.accentFill.opacity(0.18) : BrandColors.card)
                        } else {
                            NavigationLink(value: item) { itemRow(item) }
                                .listRowBackground(BrandColors.card)
                        }
                    }
                } header: {
                    sectionHeader(section.title, first: model.appUpdate.loopURL == nil && section == MoreSection.allCases.first)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.top, sizeClass == .regular ? nil : DSSpacing.s2, for: .scrollContent)
        .contentMargins(.horizontal, sizeClass == .regular ? nil : BrandConstants.screenPadding, for: .scrollContent)
        .background(BrandBackground())
        .task { await model.account.refresh() }
        .task { if !trainer.isLoaded { await trainer.load() } }
        .navigationTitle(AppSection.more.title)
        .toolbarTitleDisplayMode(.inline)
        .toolbar(removing: .title)
        .toolbarVisibility(sizeClass == .regular ? .automatic : .hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func sectionHeader(_ title: String, first: Bool) -> some View {
        if sizeClass != .regular, first {
            VStack(alignment: .leading, spacing: DSSpacing.sectionTop) {
                DSScreenHeader(title: AppSection.more.title)
                    .textCase(nil)
                DSSectionTitle(title)
                    .padding(.leading, MoreConstants.sectionHeaderInset)
            }
            .listRowInsets(EdgeInsets())
        } else {
            DSSectionTitle(title)
        }
    }

    private func isVisible(_ item: MoreItem) -> Bool {
        item != .garmin || model.watchKind?.usesGarmin != false
    }

    private func itemRow(_ item: MoreItem) -> some View {
        HStack(spacing: 12) {
            itemIcon(item)
            if item == .week {
                Text(item.title).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                Spacer(minLength: 0)
                Text(status(item)).font(.subheadline).foregroundStyle(BrandColors.dim).lineLimit(1)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(status(item)).font(.caption).foregroundStyle(BrandColors.dim).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            if let color = dotColor(item) {
                Circle()
                    .fill(color)
                    .frame(width: AppConstants.moreStatusDotSize, height: AppConstants.moreStatusDotSize)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func itemIcon(_ item: MoreItem) -> some View {
        if let brand = item.brand {
            BrandLogoView(service: brand)
        } else {
            Image(systemName: item.systemImage)
                .font(.system(size: MoreConstants.iconSymbolSize, weight: .semibold))
                .foregroundStyle(BrandColors.text)
                .frame(width: AppConstants.moreIconSize, height: AppConstants.moreIconSize)
                .background(BrandColors.iconTile, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
                .accessibilityHidden(true)
        }
    }

    private func dotColor(_ item: MoreItem) -> Color? {
        switch model.moreConnectionState(item) {
        case .connected: BrandColors.accent
        case .attention: BrandColors.attention
        case .off, nil: nil
        }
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
        case .account: model.account.user.map { "\($0.name) · \($0.email)" } ?? AccountConstants.accountTitle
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
