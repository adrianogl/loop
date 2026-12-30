import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerView: View {
    @Environment(AppModel.self) private var app
    var header: AnyView?
    var splitWidth: CGFloat?
    @Binding var chosen: TrainerRoute?
    @State private var newPlan: TrainerNewPlanRequest?
    @State private var adjust: TrainerAdjustEntry?
    @State private var weekSuggestion: TrainerWeekSuggestion?
    @Query private var history: [ActivityRecord]
    @Query private var races: [RaceRecord]
    @State private var recordTimeline = RecordTimelineCache()
    @AppStorage(TrainerMFITConstants.keptDefaultsKey, store: AccountScope.current.defaults) private var keptSwaps = ""

    private typealias T = TrainerPlanPageText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        Group {
            if let splitWidth, let plan = model.plan, let start = model.weekLayout.focus?.start {
                splitContent(plan, start: start, width: splitWidth)
            } else {
                scrollContent
            }
        }
        .background(BrandBackground())
        .task(id: app.closingKey(model.lastClosedStart)) { await app.refreshClosing(model.lastClosedStart) }
        .navigationTitle(WorkoutConstants.listTitle)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .trainerDestinations()
        .dsModal(item: $newPlan) { TrainerNewPlanView(initialRaceId: $0.raceId) }
        .dsModal(item: $weekSuggestion) { TrainerWeekSuggestionView(suggestion: $0) }
        .dsModal(item: $adjust) { TrainerAdjustView(entry: $0) }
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

    init(header: AnyView? = nil, splitWidth: CGFloat? = nil, chosen: Binding<TrainerRoute?> = .constant(nil)) {
        self.header = header
        self.splitWidth = splitWidth
        _chosen = chosen
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let header { header }
                sendFailure
                if let plan = model.plan {
                    if model.cycleEnded {
                        endedContent(plan)
                    } else {
                        weekContent(plan)
                    }
                } else if model.isLoaded {
                    noPlanContent
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
    }

    private func splitContent(_ plan: TrainerPlan, start: Day, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let header {
                header.padding(.horizontal, BrandConstants.screenPadding).padding(.top, DSSpacing.s2)
            }
            TrainerWeekSplit(start: start, width: width, closed: closedWeek, chosen: $chosen) { selected in
                sendFailure
                notices
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    if isClosedOnTop { closedCard }
                    weekHeader(plan, level: .subpage)
                    board(selected: selected)
                }
                .syncSkeleton(model.isAdjusting, height: SkeletonConstants.trainerWeekHeight)
                goalCard(plan)
                planActions(plan, closed: isClosedOnTop ? nil : closedWeek)
            }
        }
    }

    @ViewBuilder
    private var sendFailure: some View {
        if !model.isSendingToGarmin, let failure = TrainerSendStore().lastFailure() {
            Button { DeepLinkCenter.shared.open(DeepLinkConstants.moreWatchURL) } label: {
                TrainerWarningLine(text: WeeklyPublishText.sendFailedTitle + T.sentenceJoiner + WeeklyPublishText.sendFailed(failure))
            }
            .buttonStyle(.plain)
        }
    }

    private var autoSendKey: String {
        let plan = model.plan
        return [String(plan?.versions.count ?? 0), String(plan?.strength.count ?? 0), model.currentDay.iso, String(app.garminAccount.isSignedIn)].joined(separator: "|")
    }

    @ViewBuilder
    private func weekContent(_ plan: TrainerPlan) -> some View {
        TrainerNextPlanSection()
        if plan.cycle != nil { TrainerRenewalSection() }
        goalCard(plan)
        suggestions
        weekHeader(plan)
        planBody(plan)
            .syncSkeleton(model.isAdjusting, height: SkeletonConstants.trainerWeekHeight)
    }

    @ViewBuilder
    private var notices: some View {
        TrainerNextPlanSection()
        if model.plan?.cycle != nil { TrainerRenewalSection() }
        suggestions
    }

    @ViewBuilder
    private func goalCard(_ plan: TrainerPlan) -> some View {
        if plan.cycle == nil {
            TrainerGoalCard(plan: plan, weeksToTarget: showsTargetInHeader(plan) ? nil : model.weeksToTarget)
        } else {
            let race = TrainerCycleRaceText.race(among: races, today: model.currentDay)
            TrainerCycleCard(plan: plan, cells: model.weekCells, week: model.visibleWeek, today: model.currentDay, race: race) { action in
                switch action {
                case .createPlan: newPlan = TrainerNewPlanRequest(raceId: race?.id)
                case .adjustWeek: adjust = TrainerAdjustEntry()
                }
            }
        }
    }

    @ViewBuilder
    private var suggestions: some View {
        TrainerWeekSuggestionSection { weekSuggestion = $0 }
        if let swap = model.legSwapSuggestion(kept: Set(keptSwaps.split(separator: ",").map(String.init))) {
            TrainerLegSwapCard(swap: swap) {
                model.applyLegSwap(swap)
            } onKeep: {
                keptSwaps = (keptSwaps.split(separator: ",").map(String.init) + [swap.quality.day.iso]).joined(separator: ",")
            }
        }
    }

    private func headerRaceDay(_ plan: TrainerPlan) -> Day? {
        TrainerCycleRaceText.raceDay(target: plan.target, races: races, today: model.currentDay)
    }

    private func showsTargetInHeader(_ plan: TrainerPlan) -> Bool {
        guard !model.cycleEnded, let race = headerRaceDay(plan) else { return false }
        return race == plan.target.date
    }

    private func weekHeader(_ plan: TrainerPlan, level: DSAnswerLevel = .page) -> some View {
        let week = model.visibleWeek
        let race = headerRaceDay(plan).map { RaceCountdownText.plan(today: model.currentDay, race: $0) }
        return VStack(alignment: .leading, spacing: DSSpacing.s1) {
            if let eyebrow = T.weekEyebrow(index: week?.number, total: plan.weekCount, cells: model.weekCells, race: race) {
                Text(eyebrow).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            DSAnswerHeadline(primary: T.weekHeadline(week), secondary: T.weekSubheadline(model.weekLayout.focus?.start ?? model.visibleWindow.weekStart), level: level)
        }
        .padding(.top, DSSpacing.s2)
    }

    @ViewBuilder
    private func planBody(_ plan: TrainerPlan) -> some View {
        if isClosedOnTop { closedCard }
        planWeek(plan, closed: isClosedOnTop ? nil : closedWeek)
    }

    private var isClosedOnTop: Bool { !model.hasStartedReleasedWeek }

    private var closedWeek: WeekClosingHeader? {
        app.closedWeekHeader
    }

    @ViewBuilder
    private var closedCard: some View {
        if let closed = closedWeek { WeekClosingCard(start: closed.start, title: closed.title, detail: closed.detail, status: WeekClosingText.status(app.closedWeekSend)) }
    }

    @ViewBuilder
    private func planWeek(_ plan: TrainerPlan, closed: WeekClosingHeader?) -> some View {
        board(selected: nil)
        if let upNext = model.upNext {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSectionTitle(upNext.next.workout.day == model.currentDay ? T.todayTitle : T.nextTitle)
                TrainerUpNextCard(upNext: upNext, today: model.currentDay)
            }
        }
        planActions(plan, closed: closed)
    }

    @ViewBuilder
    private func board(selected: TrainerRoute?) -> some View {
        if let focus = model.weekLayout.focus {
            TrainerWeekBoard(
                group: focus, currentDay: model.currentDay, difficulty: model.weekDifficulty(focus), showsTitle: false, selected: selected,
                timeline: recordTimeline.timeline(records: history)
            )
        }
    }

    @ViewBuilder
    private func planActions(_ plan: TrainerPlan, closed: WeekClosingHeader?) -> some View {
        if model.saveFailed {
            TrainerWarningLine(text: TrainerText.saveError)
        }
        adjustButton
        linkLanes(plan, closed: closed)
    }

    private var adjustButton: some View {
        VStack(spacing: DSSpacing.s2) {
            Button { adjust = TrainerAdjustEntry() } label: {
                Label(TrainerAdjustText.weekButton, systemImage: TrainerAdjustConstants.buttonSymbol)
            }
            .buttonStyle(.ds(splitWidth == nil ? .primary : .secondary))
            Text(TrainerAdjustText.weekHint).font(.footnote).foregroundStyle(BrandColors.dim).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func linkLanes(_ plan: TrainerPlan, closed: WeekClosingHeader?) -> some View {
        DSLaneGroup {
            if let closed { WeekClosingLane(week: closed) }
            NavigationLink(value: TrainerRoute.weeks) {
                DSLane(title: T.cycleWeeks, value: "\(plan.weekCount)", style: .text, showsChevron: true)
            }
            .buttonStyle(.cardLink)
            if let challenge = app.gamification.snapshot?.challenge, app.gamification.snapshot?.isActive == true {
                DSLane(title: GamificationText.challengeGoal(challenge), detail: GamificationText.compactLine(challenge))
            }
            if model.showsCycleBanner, model.cycleReview != nil {
                NavigationLink(value: TrainerRoute.cycle) { DSLane(title: TrainerCycleText.analysisTitle, showsChevron: true) }
                    .buttonStyle(.cardLink)
            }
            if let version = model.latestVersion {
                NavigationLink(value: TrainerRoute.changes) {
                    DSLane(title: T.changesLane, detail: model.hasUnseenVersion ? TrainerText.triggerText(version, plan: plan) : nil, value: T.version(version), style: .text, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
        }
    }

    @ViewBuilder
    private func endedContent(_ plan: TrainerPlan) -> some View {
        let review = model.cycleReview
        TrainerNextPlanSection()
        closedCard
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(T.endedCaption(weeks: plan.weekCount)).font(.footnote).foregroundStyle(BrandColors.dim)
            DSAnswerHeadline(primary: TrainerCycleText.bannerTitle, secondary: review.flatMap { T.endedSecondary($0, goalMeters: plan.target.distanceMeters) })
        }
        if let review {
            DSLaneGroup {
                if !review.weeks.isEmpty {
                    DSLane(title: T.volumeDone, value: TrainerCycleText.volumeDone(review))
                }
                DSLane(title: T.suggestion, value: TrainerCycleText.suggestionLine(review, dated: plan.target.date != nil), style: .strong)
                NavigationLink(value: TrainerRoute.cycle) { DSLane(title: TrainerCycleText.analysisTitle, showsChevron: true) }
                    .buttonStyle(.cardLink)
            }
        }
        Button(TrainerText.newPlanTitle) { newPlan = TrainerNewPlanRequest() }
            .buttonStyle(.ds(.primary))
        DSLaneGroup(title: T.thisWeek) {
            DSLane(title: T.noRunInPlan, value: T.dash, style: .text, dimmed: true)
            NavigationLink(value: TrainerRoute.strength) {
                DSLane(title: T.strengthSessions(model.strengthSessions.count), showsChevron: true)
            }
            .buttonStyle(.cardLink)
        }
    }

    private var noPlanContent: some View {
        let sessions = model.strengthSessions.sorted { $0.weekday < $1.weekday }
        let mfitDays = sessions.filter { $0.source == .mfit }.map { TrainerText.weekdayName($0.weekday - 1) }
        return VStack(alignment: .leading, spacing: DSSpacing.s4) {
            DSAnswerHeadline(primary: T.noPlanHeadline, secondary: sessions.isEmpty ? nil : T.noPlanSecondary)
            closedCard
            if !sessions.isEmpty {
                DSLaneGroup(title: T.strengthWeekTitle(model.currentDay)) {
                    ForEach(sessions) { session in
                        DSLane(title: TrainerText.weekdayName(session.weekday - 1), detail: session.source == .trainer ? TrainerStrengthText.caption(session) : nil) {
                            HStack(spacing: DSSpacing.s2) {
                                Text(session.source == .trainer ? TrainerStrengthText.focusName(session.group) : session.name)
                                    .font(.subheadline).foregroundStyle(BrandColors.text)
                                TrainerStrengthSourceChip(source: session.source)
                            }
                        }
                    }
                }
                HStack(alignment: .firstTextBaseline) {
                    if !mfitDays.isEmpty {
                        Text(String(format: TrainerStrengthText.mfitDaysFormat, mfitDays.joined(separator: ", "))).font(.footnote).foregroundStyle(BrandColors.dim)
                    }
                    Spacer(minLength: DSSpacing.s2)
                    NavigationLink(value: TrainerRoute.strength) { Text(CardLinkConstants.strength).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent) }
                        .buttonStyle(.cardLink)
                        .frame(minHeight: TrainerPlanPageConstants.linkHeight)
                }
            } else {
                Text(TrainerText.strengthCardEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            VStack(spacing: DSSpacing.s2) {
                Button(TrainerStrengthText.createRunPlan) { newPlan = TrainerNewPlanRequest() }
                    .buttonStyle(.ds(.primary))
                Text(T.doneHint).font(.footnote).foregroundStyle(BrandColors.dim).frame(maxWidth: .infinity)
            }
        }
    }
}

struct TrainerWarningLine: View {
    let text: String

    var body: some View {
        Text(TrainerPlanPageText.warning(text))
            .font(.subheadline)
            .foregroundStyle(BrandColors.attentionText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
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
            case .strengthDay(let iso, let id): TrainerStrengthDestination(iso: iso, sessionId: id)
            case .weeks: TrainerWeeksView()
            case .cycles: TrainerCyclesView()
            case .week(let iso): TrainerWeekPage(iso: iso)
            case .strengthPlan: TrainerStrengthPage()
            case .history: TrainerHistoryPage()
            case .planSettings: TrainerPlanSettingsPage()
            case .race(let id): NextRaceView(raceId: id)
            }
        }
    }
}

extension View {
    func trainerDestinations() -> some View {
        modifier(TrainerDestinations())
    }
}
