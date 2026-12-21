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
    @State private var adjust: TrainerAdjustEntry?
    @Query private var history: [ActivityRecord]
    @State private var recordTimeline = RecordTimelineCache()
    @AppStorage(TrainerMFITConstants.keptDefaultsKey, store: AccountScope.current.defaults) private var keptSwaps = ""

    private typealias T = TrainerPlanPageText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let header { header }
                if !model.isSendingToGarmin, let failure = TrainerSendStore().lastFailure() {
                    Button { DeepLinkCenter.shared.open(DeepLinkConstants.moreWatchURL) } label: {
                        TrainerWarningLine(text: WeeklyPublishText.sendFailedTitle + T.sentenceJoiner + WeeklyPublishText.sendFailed(failure))
                    }
                    .buttonStyle(.plain)
                }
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
        .background(BrandBackground())
        .navigationTitle(WorkoutConstants.listTitle)
        .toolbarVisibility(.hidden, for: .navigationBar)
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

    @ViewBuilder
    private func weekContent(_ plan: TrainerPlan) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if let progress = TrainerText.weekProgress(TrainerText.weekProgress(index: model.currentWeekIndex, total: plan.weeks.count), cells: model.weekCells) {
                Text(T.capitalized(progress)).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            DSAnswerHeadline(primary: T.goalHeadline(plan.target), secondary: model.weeksToTarget.map(T.weeksLeft))
        }
        TrainerGoalLane(plan: plan)
        if let swap = model.legSwapSuggestion(kept: Set(keptSwaps.split(separator: ",").map(String.init))) {
            TrainerLegSwapCard(swap: swap) {
                model.applyLegSwap(swap)
            } onKeep: {
                keptSwaps = (keptSwaps.split(separator: ",").map(String.init) + [swap.quality.day.iso]).joined(separator: ",")
            }
        }
        planBody(plan)
            .syncSkeleton(model.isAdjusting, height: SkeletonConstants.trainerWeekHeight)
    }

    @ViewBuilder
    private func planBody(_ plan: TrainerPlan) -> some View {
        let layout = model.weekLayout
        let timeline = recordTimeline.timeline(records: history)
        if let focus = layout.focus {
            TrainerWeekBoard(group: focus, currentDay: model.currentDay, difficulty: model.weekDifficulty(focus), timeline: timeline)
        }
        if let upNext = model.upNext {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSectionTitle(upNext.next.workout.day == model.currentDay ? T.todayTitle : T.nextTitle)
                TrainerUpNextCard(upNext: upNext, today: model.currentDay)
            }
        }
        if model.saveFailed {
            TrainerWarningLine(text: TrainerText.saveError)
        }
        adjustButton
        linkLanes(plan, layout: layout)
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
    }

    private func linkLanes(_ plan: TrainerPlan, layout: TrainerWeekLayout) -> some View {
        DSLaneGroup {
            if let next = layout.upcoming.first {
                NavigationLink(value: TrainerRoute.week(next.start.iso)) {
                    DSLane(title: next.title, value: TrainerText.weekCaption(plannedMeters: next.plannedKilometers.map { $0 * TrainerConstants.metersPerKilometer }), style: .text, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
            NavigationLink(value: TrainerRoute.weeks) {
                DSLane(title: T.allWeeks, value: "\(plan.weeks.count)", style: .text, showsChevron: true)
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
                    DSLane(title: T.changesLane, detail: model.hasUnseenVersion ? TrainerText.triggerText(version) : nil, value: T.version(version), style: .text, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
        }
    }

    @ViewBuilder
    private func endedContent(_ plan: TrainerPlan) -> some View {
        let review = model.cycleReview
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(T.endedCaption(weeks: plan.weeks.count)).font(.footnote).foregroundStyle(BrandColors.dim)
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
        Button(TrainerText.newPlanTitle) { showsNewPlan = true }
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
                Button(TrainerStrengthText.createRunPlan) { showsNewPlan = true }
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
            case .strengthDay(let iso, let id): TrainerStrengthWorkoutView(iso: iso, sessionId: id)
            case .weeks: TrainerWeeksView()
            case .week(let iso): TrainerWeekPage(iso: iso)
            case .run: TrainerRunPage()
            case .strengthPlan: TrainerStrengthPage()
            case .courses: CourseListView()
            case .history: TrainerHistoryPage()
            }
        }
    }
}

extension View {
    func trainerDestinations() -> some View {
        modifier(TrainerDestinations())
    }
}
