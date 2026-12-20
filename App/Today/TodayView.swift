import Insights
import SwiftData
import SwiftUI
import LoopCore
import Metrics

struct TodayView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var contentWidth: Double = 0
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0
    @Binding var path: [TodayRoute]
    var openSettings: () -> Void = {}
    @State private var model: TodayModel?
    @State private var strength = StrengthModel()
    @State private var clock = Date.now
    @Namespace private var zoom

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if sizeClass == .regular {
                        DSScreenHeader(title: TodayConstants.todayTitle, subtitle: todaySubtitle) {
                            if let chip = app.remoteSync.chip { RemoteSyncChipView(chip: chip, action: openSettings) }
                        }
                        .padding(.bottom, DSSpacing.s2)
                    } else {
                        HStack(alignment: .center, spacing: DSSpacing.s2) {
                            Text(todaySubtitle).font(.footnote).foregroundStyle(BrandColors.dim)
                            Spacer(minLength: DSSpacing.s2)
                            if let chip = app.remoteSync.chip { RemoteSyncChipView(chip: chip, action: openSettings) }
                        }
                        .padding(.bottom, DSSpacing.s2)
                    }
                    if let model, model.isLoaded, !app.showsSkeleton {
                        cards(model)
                            .onGeometryChange(for: Double.self) { $0.size.width } action: { contentWidth = $0 }
                    } else if app.showsSkeleton {
                        FirstSyncView()
                    } else {
                        SkeletonCards(heights: SkeletonConstants.todayHeights)
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .brandRefreshable { await app.syncNow(.pull) }
            .onChange(of: model?.isLoaded) { _, loaded in
                guard loaded == true, Self.debugScrollsToEnd() else { return }
                Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    proxy.scrollTo(TodayConstants.endAnchor, anchor: .bottom)
                }
            }
            }
            .background(BrandBackground())
            .toolbarVisibility(sizeClass == .regular ? .hidden : .automatic, for: .navigationBar)
            .todayTitleBar()
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .readiness:
                    if let model { ReadinessDetailView(model: model, recovery: model.recoveryEstimate(trainer: trainerWorkouts)) }
                case .workout(let id):
                    WorkoutDetailView(activityId: id)
                case .week:
                    if let model { TodayWeekDetailView(model: model, trainer: trainerWorkouts, goal: weeklyGoal, strength: strength) }
                case .lastRun:
                    if let model, let lastRun = model.lastRun {
                        LastRunDetailView(lastRun: lastRun, plannedKm: model.lastRunPlannedKm(trainer: trainerWorkouts))
                    }
                case .challenge:
                    if let challenge = app.gamification.snapshot?.challenge { ChallengeDetailView(challenge: challenge, allLinkTally: app.gamification.challengeTally) }
                case .planned(let id):
                    if let model, let plan = model.planned.values.joined().first(where: { $0.id == id }) {
                        PlannedWorkoutDetailView(plan: plan, week: model.planned.values.joined().sorted { $0.day < $1.day })
                            .navigationTransition(.zoom(sourceID: TodayConstants.workoutZoomID, in: zoom))
                    }
                case .trainerDay(let iso):
                    TrainerDayScreen(iso: iso)
                        .navigationTransition(.zoom(sourceID: TodayConstants.workoutZoomID, in: zoom))
                }
            }
        }
        .task(id: app.dataToken) {
            await Task.yield()
            if model == nil {
                model = await TodayModel.restored(container: app.container, snapshots: app.snapshots)
            }
            let loaded = TodayModel(container: app.container, today: Day.today(), snapshots: app.snapshots)
            await loaded.load()
            guard !Task.isCancelled else { return }
            model = loaded
            await loaded.loadGarminReadiness(client: app.garminAccount.client)
            await loaded.loadPlanned(client: app.garminAccount.client)
            await loaded.loadPlannedHistory(client: app.garminAccount.client, plan: app.trainer.sentPlanKilometers)
            writeWidgetSnapshot()
            await loaded.refreshSentence()
            writeWidgetSnapshot()
        }
        .task(id: app.dataToken) {
            await app.trainer.load()
            if app.trainer.plan == nil {
                await app.trainer.loadExternal(client: app.garminAccount.client)
            }
            await app.gamification.refresh(trainer: app.trainer, container: app.container)
            await strength.load(container: app.container, client: app.mfitAccount.client, plan: app.trainer.plan, garmin: app.garminAccount.client)
            writeWidgetSnapshot()
            if app.mfitAccount.isSignedIn {
                await app.trainer.syncStrength(TrainerMFITStrength.sessions(program: strength.program, schedule: StrengthSchedule()))
            }
        }
        .task(id: app.mfitAccount.revision) {
            await strength.load(container: app.container, client: app.mfitAccount.client, plan: app.trainer.plan)
        }
        .task(id: app.syncStatus) {
            clock = .now
            try? await Task.sleep(for: .seconds(TodayConstants.syncUpdatedNowSeconds))
            clock = .now
        }
        .task(id: app.garminAccount.isSignedIn) {
            guard let model, app.garminAccount.isSignedIn else { return }
            await model.loadGarminReadiness(client: app.garminAccount.client)
            await model.loadPlanned(client: app.garminAccount.client)
            await model.loadPlannedHistory(client: app.garminAccount.client, plan: app.trainer.sentPlanKilometers)
        }
    }

    private var trainerWorkouts: [TrainerWorkout] { app.trainer.activeWorkouts }

    private var todaySubtitle: String {
        TodayText.subtitle(
            date: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(WorkoutConstants.locale)),
            sync: app.syncStatus, isStale: model?.isStale == true, now: clock
        )
    }

    private func writeWidgetSnapshot() {
        guard let model, model.isLoaded else { return }
        let report = model.currentWeekReport(trainer: app.trainer.activeWorkouts)
        var title: String?
        var detail: String?
        switch workoutPick(model)?.today {
        case .garmin(let plan): title = plan.title; detail = PlanText.estimate(plan, fallback: app.trainer.easyPaceBand)
        case .trainer(let row): title = row.workout.title; detail = "\(TodayText.decimal(row.workout.totalMeters / 1_000, fractionDigits: 1)) km"
        case nil: break
        }
        WidgetSnapshotWriter.write(WidgetSnapshot(
            score: model.todayScore,
            verdict: model.readinessStage == .final ? model.summary.verdict.flatMap { TodayConstants.verdictPhrases[$0] } : nil,
            readinessLine: model.readinessStage == .final ? WidgetSnapshotWriter.firstSentence(model.readinessSentence) : nil,
            workoutTitle: title,
            workoutDetail: detail,
            strengthTitle: strength.weekWorkouts.first { $0.day == model.today.iso }.map { StrengthText.shortTitle($0.title) },
            raceName: report.race?.name,
            raceDays: report.race?.days,
            weekText: report.plannedKm.map { "Semana: \(TodayText.decimal(report.doneKm, fractionDigits: 0)) de \(TodayText.decimal($0, fractionDigits: 0)) km" },
            updatedAt: .now
        ))
    }

    private var twoColumns: Bool {
        sizeClass == .regular && contentWidth >= TodayConstants.twoColumnMinWidth
    }

    @ViewBuilder
    private func cards(_ model: TodayModel) -> some View {
        let spacing = TodayConstants.blockSpacing
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            let answer = TodayAnswerText.answer(answerInput(model))
            DSAnswerHeadline(primary: answer.primary, secondary: answer.secondary)
                .padding(.top, TodayConstants.headlineTopSpacing)
            if app.installExpiry.showsNotice {
                Text(String(format: TodayConstants.warningTitleFormat, app.installExpiry.title, app.installExpiry.text))
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let live = StrengthLiveModel.shared.live {
                StrengthLiveTodayCard(snapshot: live)
            }
            if twoColumns {
                ProportionalHStack(weights: [1, 1], spacing: spacing) {
                    VStack(alignment: .leading, spacing: spacing) {
                        nowBlock(model)
                        todayBlock(model)
                        phaseBlock
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: spacing) {
                        weekBlock(model)
                        goalBlock(model)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                VStack(alignment: .leading, spacing: spacing) {
                    nowBlock(model)
                    todayBlock(model)
                    weekBlock(model)
                    goalBlock(model)
                    phaseBlock
                }
                .id(TodayConstants.endAnchor)
            }
        }
    }

    private func legDay(_ model: TodayModel) -> StrengthLegDay? {
        strength.legDay(before: model.today, planned: app.trainer.plannedLegs(on: model.today.adding(days: -1)))
    }

    private func answerInput(_ model: TodayModel) -> TodayAnswerInput {
        let pick = workoutPick(model)
        var today = pick.flatMap { answerWorkout($0.today) }
        var done = false
        if case .trainer(let row) = pick?.today, row.run != nil { done = true }
        if today == nil, model.weekRuns[model.today]?.isEmpty == false {
            today = TodayAnswerWorkout(name: model.lastRun?.kind.flatMap { LastRunConstants.kindTitles[$0] } ?? TodayAnswerText.runFallback)
            done = true
        }
        let tomorrow = model.today.adding(days: 1)
        return TodayAnswerInput(
            today: today,
            todayDone: done,
            tomorrow: pick.flatMap { answerWorkout($0.tomorrow) },
            tomorrowStrength: strength.weekWorkouts.contains { $0.day == tomorrow.iso },
            liveStrength: StrengthLiveModel.shared.live?.session.plan.title,
            hasPlan: app.trainer.hasActivePlan || pick != nil,
            stage: model.readinessStage,
            verdict: model.summary.verdict ?? model.summary.readiness.map { readinessVerdict(score: $0.score) },
            daysSinceLastRun: model.lastRun?.day.map { $0.days(until: model.today) }
        )
    }

    private func answerWorkout(_ source: TodayWorkoutSource?) -> TodayAnswerWorkout? {
        switch source {
        case .garmin(let plan): TodayAnswerWorkout(name: PlanText.title(plan.title), kilometers: plan.estimatedMeters.map { $0 / WorkoutConstants.metersPerKilometer })
        case .trainer(let row): TodayAnswerWorkout(name: TrainerText.kindName(row.workout.kind), kilometers: row.workout.totalMeters / WorkoutConstants.metersPerKilometer)
        case nil: nil
        }
    }

    @ViewBuilder
    private func nowBlock(_ model: TodayModel) -> some View {
        ReadinessHeroCard(model: model, overload: model.overload, recovery: model.recoveryEstimate(trainer: trainerWorkouts), legDay: legDay(model))
            .syncSkeleton(app.isRefreshing && model.readinessStage == .waiting, height: SkeletonConstants.readinessHeight)
    }

    @ViewBuilder
    private var phaseBlock: some View {
        if let snapshot = app.gamification.snapshot, snapshot.isActive, snapshot.streak.current > 0 || snapshot.challenge != nil {
            DSLaneGroup(title: TodayConstants.phaseTitle) {
                if let challenge = snapshot.challenge {
                    NavigationLink(value: TodayRoute.challenge) {
                        DSLane(title: GamificationText.challengeGoal(challenge), detail: GamificationText.compactLine(challenge), showsChevron: true)
                    }
                    .buttonStyle(.cardLink)
                }
                if snapshot.streak.current > 0 {
                    DSLane(title: TodayConstants.streakLane, value: String(format: TodayConstants.streakValueFormat, snapshot.streak.current))
                }
            }
        }
    }

    @ViewBuilder
    private func todayBlock(_ model: TodayModel) -> some View {
        if !model.plannedLoaded || !strength.isLoaded || !app.trainer.isLoaded {
            SkeletonCards(heights: [SkeletonConstants.todayWorkoutHeight])
        } else {
            let pick = workoutPick(model)
            if let pick {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    blockLabel(pick.today == nil ? TodayConstants.tomorrowTitle : TodayConstants.todayBlockTitle)
                    TodayWorkoutCard(model: model, trainer: app.trainer, pick: pick, legDay: legDay(model), zoom: zoom)
                }
            }
            TodayStrengthCard(showsLabel: pick == nil) {
                blockLabel(TodayConstants.todayBlockTitle)
            }
        }
    }

    @ViewBuilder
    private func weekBlock(_ model: TodayModel) -> some View {
        let report = model.shownWeekReport(trainer: trainerWorkouts)
        let isCurrentWeek = report.start == Day.today().weekStart
        let isClosed = WeeklyReportBuilder.shownWeek(today: model.today, report: report).isClosed
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            blockLabel(WeeklyReportText.groupTitle(report, isClosed: isClosed))
            TodayWeekCard(
                report: report,
                isClosed: isClosed,
                series: model.volumeSeries,
                strength: isCurrentWeek ? strength.weekTitles : [:],
                warnings: isCurrentWeek ? strength.warnings : []
            )
            .syncSkeleton(app.isRefreshing, height: SkeletonConstants.weekHeight)
        }
        if let lastRun = model.lastRun {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                blockLabel(TodayConstants.lastRunTitle)
                LastRunCompactCard(lastRun: lastRun, plannedKm: model.lastRunPlannedKm(trainer: trainerWorkouts))
                    .syncSkeleton(app.isRefreshing, height: SkeletonConstants.lastRunHeight)
            }
        }
    }

    @ViewBuilder
    private func goalBlock(_ model: TodayModel) -> some View {
        if let goal = model.goals.lazy.compactMap(Self.timeGoal).first {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                blockLabel(TodayConstants.goalTitle)
                TodayGoalBlock(snapshot: goal.snapshot, today: goal.today, target: goal.target)
            }
        }
    }

    private static func timeGoal(_ snapshot: GoalSnapshot) -> (snapshot: GoalSnapshot, today: Double, target: Double)? {
        guard case .time(let progress) = snapshot.progress, progress.achievedOn == nil, let today = progress.todaySeconds, let target = snapshot.targetSeconds else { return nil }
        return (snapshot, today, target)
    }

    private func blockLabel(_ text: String) -> some View {
        DSSectionTitle(text)
    }

    private func workoutPick(_ model: TodayModel) -> TodayWorkoutPick? {
        let trainer = app.trainer
        return TodayWorkoutPicker.pick(
            garminToday: model.todayPlan,
            trainerToday: trainer.todayRow(for: model.today),
            garminTomorrow: model.tomorrowPlan,
            trainerTomorrow: trainer.todayRow(for: model.today.adding(days: 1))
        )
    }

    private static func debugScrollsToEnd(defaults: UserDefaults = .standard) -> Bool {
        #if DEBUG
        return defaults.bool(forKey: AppConstants.todayScrollDefaultsKey)
        #else
        return false
        #endif
    }
}
