import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerView: View {
    @Environment(AppModel.self) private var app
    var header: AnyView?
    @State private var showsNewPlan = false
    @State private var toggledWeeks: Set<String> = []
    @State private var highlightedWeek: String?
    @State private var showsPastWeeks = false
    @State private var showsUpcomingWeeks = false
    @State private var adjust: TrainerAdjustEntry?
    @Query private var history: [ActivityRecord]
    @State private var recordTimeline = RecordTimelineCache()
    @AppStorage(TrainerMFITConstants.keptDefaultsKey, store: AccountScope.current.defaults) private var keptSwaps = ""

    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let header { header } else { DSScreenHeader(title: TrainerText.title) }
                    if !model.isSendingToGarmin, let failure = TrainerSendStore().lastFailure() {
                        Button { DeepLinkCenter.shared.open(DeepLinkConstants.moreWatchURL) } label: {
                            DSNotice(tone: .error, title: WeeklyPublishText.sendFailedTitle, text: WeeklyPublishText.sendFailed(failure))
                        }
                        .buttonStyle(.plain)
                    }
                    if let plan = model.plan {
                        weekContent(plan, proxy: proxy)
                    } else if model.isLoaded {
                        noPlanStrength
                        emptyState
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .background(BrandBackground())
        .dsLargeTitle(header == nil ? TrainerText.title : WorkoutConstants.listTitle)
        .trainerDestinations()
        .sheet(isPresented: $showsNewPlan) { TrainerNewPlanView() }
        .sheet(item: $adjust) { TrainerAdjustView(entry: $0) }
        .task(id: autoSendKey) {
            let client = app.garminAccount.client
            Task { await model.autoSend(client: client) }
        }
        .task { await model.load() }
        .task(id: app.garminAccount.isSignedIn) {
            await model.loadExternal(client: app.garminAccount.client)
        }
        .task(id: app.mfitAccount.revision) {
            guard app.mfitAccount.isSignedIn else { return }
            await model.syncStrength(TrainerMFITStrength.sessions(program: StrengthProgramStore().load().program, schedule: StrengthSchedule()))
        }
    }

    private var autoSendKey: String {
        let plan = model.plan
        return [String(plan?.versions.count ?? 0), String(plan?.strength.count ?? 0), model.currentDay.iso, String(app.garminAccount.isSignedIn)].joined(separator: "|")
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(TrainerStrengthText.runPlanTitle).font(.headline).foregroundStyle(BrandColors.text)
            Text(TrainerStrengthText.runPlanBody).font(.footnote).foregroundStyle(BrandColors.dim)
            Button(TrainerStrengthText.createRunPlan) { showsNewPlan = true }
                .buttonStyle(.ds(.secondary))
        }
        .brandCard()
    }

    private var noPlanStrength: some View {
        let sessions = model.strengthSessions.sorted { $0.weekday < $1.weekday }
        let mfitDays = sessions.filter { $0.source == .mfit }.map { TrainerText.weekdayName($0.weekday - 1) }
        return VStack(alignment: .leading, spacing: 8) {
            DSCardLabel(TrainerStrengthText.weekTitle)
            ForEach(sessions.filter { $0.source == .trainer }) { session in
                HStack(spacing: 10) {
                    Text(TrainerText.weekdayName(session.weekday - 1)).font(.caption.weight(.bold)).foregroundStyle(BrandColors.text)
                        .frame(width: TrainerConstants.dayDateWidth, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(TrainerStrengthText.focusName(session.group)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                        Text(TrainerStrengthText.caption(session)).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                    Spacer(minLength: 6)
                    TrainerStrengthSourceChip(source: .trainer)
                }
            }
            if !mfitDays.isEmpty {
                Text(String(format: TrainerStrengthText.mfitDaysFormat, mfitDays.joined(separator: ", "))).font(.caption).foregroundStyle(BrandColors.dim)
            }
            if sessions.isEmpty {
                DSEmptyState(symbol: "dumbbell", title: TrainerText.strengthCardEmptyTitle, text: TrainerText.strengthCardEmpty)
            }
            NavigationLink(value: TrainerRoute.strength) { CardLinkFooter(title: CardLinkConstants.strength) }
                .buttonStyle(.cardLink)
        }
        .brandCard()
    }

    @ViewBuilder
    private func weekContent(_ plan: TrainerPlan, proxy: ScrollViewProxy) -> some View {
        if let upNext = model.upNext {
            TrainerUpNextCard(upNext: upNext, today: model.currentDay)
        }
        if let swap = model.legSwapSuggestion(kept: Set(keptSwaps.split(separator: ",").map(String.init))) {
            TrainerLegSwapCard(swap: swap) {
                model.applyLegSwap(swap)
            } onKeep: {
                keptSwaps = (keptSwaps.split(separator: ",").map(String.init) + [swap.quality.day.iso]).joined(separator: ",")
            }
        }
        if model.showsCycleBanner, let review = model.cycleReview {
            cycleBanner(review, dated: plan.target.date != nil)
        }
        if model.hasUnseenVersion, let version = model.latestVersion {
            updatedBanner(version)
        }
        let ended = model.cycleEnded
        TrainerPlanHeaderCard(
            plan: plan, cells: model.weekCells, weeksToTarget: model.weeksToTarget,
            weekProgress: TrainerText.weekProgress(index: model.currentWeekIndex, total: plan.weeks.count),
            onToggleLight: { start in adjust = TrainerAdjustEntry(day: start, chip: .lighterWeek) },
            onSelect: { start in select(start, proxy: proxy) },
            cycle: ended ? model.cycleReview : nil
        )
        if ended {
            endedActions
        } else {
            activeContent(plan)
        }
    }

    @ViewBuilder
    private func activeContent(_ plan: TrainerPlan) -> some View {
        planBody(plan)
            .syncSkeleton(model.isAdjusting, height: SkeletonConstants.trainerWeekHeight)
    }

    private var endedActions: some View {
        Button(TrainerText.newPlanTitle) { showsNewPlan = true }
            .buttonStyle(.ds(.secondary))
    }

    private func cycleBanner(_ review: TrainerCycleReview, dated: Bool) -> some View {
        NavigationLink(value: TrainerRoute.cycle) { TrainerCycleBanner(review: review, dated: dated) }
            .buttonStyle(.cardLink)
    }

    private func updatedBanner(_ version: TrainerVersion) -> some View {
        NavigationLink(value: TrainerRoute.changes) {
            DSNotice(tone: .success, title: TrainerText.updatedBanner, text: TrainerText.triggerText(version), trailing: CardLinkChevron())
        }
        .buttonStyle(.cardLink)
    }

    @ViewBuilder
    private func planBody(_ plan: TrainerPlan) -> some View {
        DSSectionTitle(TrainerText.upcoming).padding(.top, DSSpacing.sectionTop).padding(.bottom, DSSpacing.sectionBottom)
        let layout = model.weekLayout
        let upNext = model.upNext
        let collapse = TrainerUpNextFinder.collapseDay(upNext: upNext, today: model.currentDay)
        let boards = model.scoreboards
        let timeline = recordTimeline.timeline(records: history)
        if let focus = layout.focus {
            weekSection(focus, timeline: timeline, collapseBefore: focus.isCurrent ? collapse : nil, nextId: upNext?.next.id)
        }
        if !layout.upcoming.isEmpty {
            weekGroupList(layout.upcoming, title: TrainerUpNextConstants.upcomingWeeksTitle, expanded: $showsUpcomingWeeks, timeline: timeline, nextId: upNext?.next.id)
        }
        if !layout.past.isEmpty {
            weekGroupList(layout.past, title: TrainerUpNextConstants.pastWeeksTitle, expanded: $showsPastWeeks, timeline: timeline, boards: boards)
        }
        if model.saveFailed {
            DSNotice(tone: .error, text: TrainerText.saveError)
        }
        adjustButton
    }

    private var adjustButton: some View {
        VStack(spacing: DSSpacing.s2) {
            Button { adjust = TrainerAdjustEntry() } label: {
                Label(TrainerAdjustText.weekButton, systemImage: TrainerAdjustConstants.buttonSymbol)
            }
            .buttonStyle(.ds(.primary))
            Text(TrainerAdjustText.weekHint).font(.footnote).foregroundStyle(BrandColors.dim).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, DSSpacing.s2)
    }

    private func select(_ start: Day, proxy: ScrollViewProxy) {
        reveal(start, proxy: proxy)
    }

    private func isOpen(_ group: TrainerWeekGroup) -> Bool {
        let byDefault = group.id == model.weekLayout.focus?.id
        return byDefault != toggledWeeks.contains(group.id)
    }

    private func setOpen(_ group: TrainerWeekGroup, _ open: Bool) {
        if isOpen(group) != open {
            if toggledWeeks.contains(group.id) { toggledWeeks.remove(group.id) } else { toggledWeeks.insert(group.id) }
        }
    }

    private func reveal(_ start: Day, proxy: ScrollViewProxy) {
        let layout = model.weekLayout
        guard let group = model.weekGroups.first(where: { $0.start == start }) else { return }
        if layout.past.contains(where: { $0.id == group.id }) { showsPastWeeks = true }
        if layout.upcoming.contains(where: { $0.id == group.id }) { showsUpcomingWeeks = true }
        setOpen(group, true)
        withAnimation { proxy.scrollTo(group.id, anchor: .top) }
        highlightedWeek = group.id
        Task {
            try? await Task.sleep(for: .seconds(TrainerConstants.highlightSeconds))
            withAnimation { highlightedWeek = nil }
        }
    }

    private func weekGroupList(_ groups: [TrainerWeekGroup], title: String, expanded: Binding<Bool>, timeline: [Int64: RunRecords], boards: [TrainerScoreboard] = [], nextId: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider().padding(.top, DSSpacing.s2)
            Button { withAnimation { expanded.wrappedValue.toggle() } } label: {
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.subheadline).foregroundStyle(BrandColors.text)
                        Text(TrainerUpNextText.weekCount(groups.count)).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                    Spacer()
                    CardDisclosure(expanded: expanded.wrappedValue)
                }
                .padding(.horizontal, TrainerConstants.weekGroupPadding + 2)
                .padding(.vertical, TrainerConstants.weekGroupPadding)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded.wrappedValue {
                ForEach(groups) { group in
                    weekSection(group, timeline: timeline, nextId: nextId, board: boards.first { $0.start == group.start })
                }
            }
        }
    }

    private func weekSection(_ group: TrainerWeekGroup, timeline: [Int64: RunRecords], collapseBefore: Day? = nil, nextId: String? = nil, board: TrainerScoreboard? = nil) -> some View {
        let open = isOpen(group)
        let difficulty = model.weekDifficulty(group)
        return VStack(alignment: .leading, spacing: 6) {
            Button { setOpen(group, !open) } label: {
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(group.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                        TrainerWeekSummary(group: group)
                        if let board {
                            if let line = TrainerUpNextText.scoreboardLine(board) {
                                Text(line).font(.caption).foregroundStyle(BrandColors.neutralText)
                            }
                            if let long = TrainerText.scoreboardLong(board) {
                                Text(long).font(.caption).foregroundStyle(board.longClosed == true ? BrandColors.accent : BrandColors.attentionText)
                            }
                        }
                    }
                    Spacer(minLength: DSSpacing.s2)
                    if let difficulty { TrainerWeekDifficultyScore(week: difficulty) }
                    CardDisclosure(expanded: open)
                }
                .padding(.horizontal, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button(model.isLightWeek(group.start.mainISOWeekStart) ? TrainerText.unmarkLight : TrainerText.markLight) {
                    adjust = TrainerAdjustEntry(day: group.start.mainISOWeekStart, chip: .lighterWeek)
                }
            }
            if open, let difficulty {
                TrainerWeekDifficultyChart(week: difficulty)
                    .brandCard()
            }
            if open {
                TrainerWeekRows(group: group, currentDay: model.currentDay, collapseBefore: collapseBefore, nextId: nextId, timeline: timeline)
            }
        }
        .padding(TrainerConstants.weekGroupPadding)
        .background(highlightedWeek == group.id ? BrandColors.accentGlow : Color.clear, in: RoundedRectangle(cornerRadius: TrainerConstants.weekGroupCorner, style: .continuous))
        .opacity(group.isPast ? 0.7 : 1)
        .id(group.id)
    }
}

struct TrainerDestinations: ViewModifier {
    func body(content: Content) -> some View {
        content.navigationDestination(for: TrainerRoute.self) { route in
            switch route {
            case .workout(let id): TrainerWorkoutDestination(activityId: id)
            case .day(let iso): TrainerDayScreen(iso: iso)
            case .changes: TrainerChangesView()
            case .strength: TrainerStrengthView()
            case .cycle: TrainerCycleView()
            case .goal: TrainerGoalView()
            case .strengthDay(let iso, let id): TrainerStrengthWorkoutView(iso: iso, sessionId: id)
            }
        }
    }
}

extension View {
    func trainerDestinations() -> some View {
        modifier(TrainerDestinations())
    }
}
