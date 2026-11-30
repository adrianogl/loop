import Insights
import SwiftUI
import TrainingCore

struct TrainerView: View {
    @Environment(AppModel.self) private var app
    var header: AnyView?
    @State private var showsNewPlan = false
    @State private var toggledWeeks: Set<String> = []
    @State private var highlightedWeek: String?
    @State private var adjust: TrainerAdjustEntry?
    @AppStorage(TrainerMFITConstants.keptDefaultsKey, store: AccountScope.current.defaults) private var keptSwaps = ""

    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let header { header } else { DSScreenHeader(title: TrainerText.title) }
                    if !model.isSendingToGarmin, let failure = TrainerSendStore().lastFailure() {
                        NavigationLink(value: TrainerRoute.plan) {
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
        .navigationBarTitleDisplayMode(.inline)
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
            plan: plan, boards: model.scoreboards, cells: model.weekCells, weeksToTarget: model.weeksToTarget,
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
        ForEach(model.weekGroups) { group in
            weekSection(group)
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
        let nextStart = model.currentDay.weekStart.adding(days: TrainerConstants.weekdayCount * TrainerConstants.expandedFutureWeeks)
        let byDefault = group.isCurrent || group.start == nextStart
        return byDefault != toggledWeeks.contains(group.id)
    }

    private func setOpen(_ group: TrainerWeekGroup, _ open: Bool) {
        if isOpen(group) != open {
            if toggledWeeks.contains(group.id) { toggledWeeks.remove(group.id) } else { toggledWeeks.insert(group.id) }
        }
    }

    private func reveal(_ start: Day, proxy: ScrollViewProxy) {
        guard let group = model.weekGroups.first(where: { $0.start == start }) else { return }
        setOpen(group, true)
        withAnimation { proxy.scrollTo(group.id, anchor: .top) }
        highlightedWeek = group.id
        Task {
            try? await Task.sleep(for: .seconds(TrainerConstants.highlightSeconds))
            withAnimation { highlightedWeek = nil }
        }
    }

    private func weekSection(_ group: TrainerWeekGroup) -> some View {
        let open = isOpen(group)
        return VStack(alignment: .leading, spacing: 6) {
            Button { setOpen(group, !open) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(group.title).font(.caption.weight(.medium)).tracking(1).textCase(.uppercase).foregroundStyle(BrandColors.dim)
                        Spacer()
                        CardDisclosure(expanded: open)
                    }
                    TrainerWeekSummary(group: group)
                }
                .padding(.horizontal, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button(model.isLightWeek(group.start) ? TrainerText.unmarkLight : TrainerText.markLight) {
                    adjust = TrainerAdjustEntry(day: group.start, chip: .lighterWeek)
                }
            }
            if open {
                TrainerWeekRows(group: group, currentDay: model.currentDay)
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
            case .plan: TrainerPlanView()
            case .workout(let id): TrainerWorkoutDestination(activityId: id)
            case .day(let iso): TrainerDayScreen(iso: iso)
            case .changes: TrainerChangesView()
            case .strength: TrainerStrengthView()
            case .cycle: TrainerCycleView()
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
