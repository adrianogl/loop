import GarminAPI
import Insights
import SwiftData
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct WorkoutDetailView: View {
    let activityId: Int64
    var onShowPlanned: (() -> Void)? = nil
    @Environment(\.modelContext) private var context
    @State private var model: WorkoutDetailModel?
    @State private var showsShare = false
    @State private var planTable: PlanDoneTable?
    @State private var garminPlan: PlannedWorkout?
    @State private var checkedGarmin = false
    @State private var goalEntries: [WorkoutGoalEntry] = []
    @State private var showsChat = false
    @State private var stravaSending = false
    @State private var stravaFeedback: StravaSendResult?
    @State private var confirmsDelete = false
    @State private var savesCourse = false
    @State private var saveOptions: CourseSaveOptions?
    @State private var savedCourseName: String?
    @State private var stops: [WorkoutStop] = []
    @State private var width: CGFloat = 0
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let model {
                        content(model, proxy: proxy)
                    } else {
                        BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.vertical, 24)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, DSSpacing.s2)
                .padding(.bottom, DSSpacing.s6)
            }
            .onChange(of: model == nil) { _, isLoading in
                guard !isLoading else { return }
                showsShare = model?.shareSource != nil && Self.debugOpensShare()
                showsChat = model?.chatContext != nil && Self.debugChatQuestion() != nil
                guard let anchor = Self.debugScrollAnchor() else { return }
                proxy.scrollTo(anchor, anchor: .top)
            }
        }
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(model?.localDay.flatMap(Day.init(iso:)).map(TrainerText.longDate) ?? "")
        .trainerHeaderActions(id: actionsKey, isVisible: model?.isRun == true && (model?.shareSource != nil || app.strava.status.connected)) { actionsMenu }
        .task(id: activityId) {
            await load()
            await refreshMissingWeather()
        }
        .task(id: planDoneKey) { refreshPlanTable() }
        .onChange(of: app.dataToken) {
            guard model?.scorePending != nil || model?.scoreWithoutWind == true else { return }
            Task { await load() }
        }
        .onChange(of: app.trainer.planZones.paces) { _, paces in model?.updateEffort(paces: paces) }
        .activityDeletion(activityId, isPresented: $confirmsDelete)
        .safeAreaInset(edge: .bottom) {
            if let stravaFeedback {
                ActivityDeleteFailureBar(tone: stravaFeedback.isSuccess ? .good : .attention, text: stravaFeedback.message) { self.stravaFeedback = nil }
            }
        }
        .dsModal(isPresented: $savesCourse) {
            if let model, let summary = model.summary, let saveOptions {
                CourseSaveView(
                    options: saveOptions,
                    subtitle: CourseSaveText.subtitle(title: summary.title, date: summary.dateText, meters: model.track.last?.distance ?? 0)
                )
            }
        }
        .task(id: SavedCourseMatchKey(activityId: activityId, trackPoints: model?.track.count ?? 0, library: app.trainer.courseLibrary)) {
            await refreshSavedCourse()
        }
        .dsModal(isPresented: $showsChat) {
            if let context = model?.chatContext {
                WorkoutChatSheet(activityId: activityId, context: context, autoQuestion: Self.debugChatQuestion())
                    .presentationSizing(.page)
            }
        }
        .dsModal(isPresented: $showsShare) {
            if let source = model?.shareSource {
                ShareStudioView(source: source)
                    .presentationSizing(.page)
            }
        }
    }

    @ViewBuilder
    private func content(_ model: WorkoutDetailModel, proxy: ScrollViewProxy) -> some View {
        if let summary = model.summary {
            if model.isRun {
                run(model, summary: summary, proxy: proxy)
            } else {
                SimpleWorkoutDetail(summary: summary, zoneShares: model.zoneShares)
            }
        } else {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                DSTrackOval(state: .empty, width: DSTrackOvalConstants.compactWidth, accessibilityName: WorkoutDetailConstants.notFoundTitle)
                DSAnswerHeadline(primary: WorkoutDetailConstants.notFoundTitle + ".", secondary: WorkoutDetailConstants.notFoundText, level: .subpage)
            }
            .padding(.top, DSSpacing.s6)
        }
    }

    private func run(_ model: WorkoutDetailModel, summary: WorkoutSummary, proxy: ScrollViewProxy) -> some View {
        let plannedRow = plannedRow(model)
        return WorkoutRunPage(
            model: model, summary: summary, planned: WorkoutPrescriptionBuilder.workout(row: plannedRow, activityId: activityId, isRun: model.isRun),
            difficulty: plannedRow.flatMap { $0.run?.activityId == activityId ? app.trainer.difficulty(for: $0) : nil }, next: app.trainer.upNext?.next.workout,
            goalEntries: goalEntries, stops: stops, planTable: planTable, garminMeters: garminPlan?.estimatedMeters, savedCourseName: savedCourseName, showsPlanLink: onShowPlanned == nil, width: width,
            onSaveCourse: {
                saveOptions = CourseSave.options(track: model.track)
                savesCourse = true
            },
            onAsk: { showsChat = true },
            onScroll: { group in withAnimation(.snappy) { proxy.scrollTo(group, anchor: .top) } }
        )
    }

    private func load() async {
        let analysis = await WorkoutAnalysisStore.load(activityId: activityId, container: context.container)
        let loaded = WorkoutDetailModel(activityId: activityId, context: context, analysis: analysis)
        loaded.updateEffort(paces: app.trainer.planZones.paces)
        model = loaded
        goalEntries = WorkoutGoalCheck.entries(activityId: activityId, blocks: loaded.blocks, context: context)
        async let plan = loadGarminPlan(loaded)
        if loaded.isRun {
            let found = await WorkoutStopsLoader.load(activityId: activityId, container: context.container)
            if !Task.isCancelled { stops = found }
        }
        garminPlan = await plan
        checkedGarmin = true
    }

    private func refreshMissingWeather() async {
        guard model?.awaitsWeather == true else { return }
        await app.refreshAwaitedWeather()
    }

    private func refreshSavedCourse() async {
        guard let track = model?.track, track.count > 1 else {
            savedCourseName = nil
            return
        }
        let library = app.trainer.courseLibrary
        let name = await Task.detached(priority: .userInitiated) {
            CourseSave.matching(track, library: library)?.name
        }.value
        guard !Task.isCancelled else { return }
        savedCourseName = name
    }

    private var actionsKey: WorkoutActionsKey {
        WorkoutActionsKey(
            activityId: activityId, canShare: model?.shareSource != nil, isConnected: app.strava.status.connected,
            isSent: app.strava.ledger.isSent(activityId), isSending: stravaSending
        )
    }

    private var actionsMenu: some View {
        Menu {
            if model?.shareSource != nil {
                Button { showsShare = true } label: {
                    Label(WorkoutDetailConstants.shareTitle, systemImage: WorkoutDetailConstants.shareSymbol)
                }
            }
            if app.strava.status.connected {
                Button(app.strava.ledger.isSent(activityId) ? StravaConstants.resendButton : StravaConstants.sendButton, systemImage: "arrow.up.forward.app") {
                    Task {
                        stravaSending = true
                        stravaFeedback = await app.strava.send(activityId: activityId)
                        stravaSending = false
                    }
                }
                .disabled(stravaSending)
            }
            Divider()
            ActivityDeleteButton(isPresented: $confirmsDelete)
        } label: {
            Image(systemName: WorkoutDetailConstants.actionsSymbol)
        }
        .accessibilityLabel(WorkoutDetailConstants.actionsTitle)
    }

    private func plannedRow(_ model: WorkoutDetailModel) -> TrainerDayRow? {
        WorkoutPrescriptionBuilder.plannedRow(model.localDay.flatMap(app.trainer.row(for:)), row: app.trainer.row(for:))
    }

    private var planDoneKey: PlanDoneKey {
        PlanDoneKey(
            model: model.map(ObjectIdentifier.init), planned: model.flatMap { WorkoutPrescriptionBuilder.workout(row: plannedRow($0), activityId: activityId, isRun: $0.isRun) },
            garminPlan: garminPlan, checkedGarmin: checkedGarmin, easyBand: app.trainer.easyPaceBand
        )
    }

    private func refreshPlanTable() {
        let key = planDoneKey
        planTable = model.flatMap { model in
            PlanDoneSource.plan(trainer: key.planned, garmin: garminPlan, checkedGarmin: checkedGarmin, workoutName: model.workoutName)
                .flatMap { PlanDoneLoader.table(model, plan: $0, easyBand: key.easyBand, context: context) }
        }
    }

    private func loadGarminPlan(_ model: WorkoutDetailModel) async -> PlannedWorkout? {
        guard model.hasPrescription, let day = model.localDay.flatMap(Day.init(iso:)), let client = app.garminAccount.client else { return nil }
        if let planned = planDoneKey.planned, PlanDoneSource.isFromTrainer(planned, workoutName: model.workoutName) { return nil }
        return (try? await PlannedWorkouts.fetch(client: client, from: day, through: day, ignoring: TrainerSendStore().settings().ignoredProviders))?.first
    }

    private static func debugChatQuestion(defaults: UserDefaults = .standard) -> String? {
        #if DEBUG
        return defaults.string(forKey: AppConstants.openChatDefaultsKey)
        #else
        return nil
        #endif
    }

    private static func debugOpensShare(defaults: UserDefaults = .standard) -> Bool {
        #if DEBUG
        return defaults.bool(forKey: AppConstants.openShareDefaultsKey)
        #else
        return false
        #endif
    }

    private static func debugScrollAnchor(defaults: UserDefaults = .standard) -> WorkoutDetailSection? {
        #if DEBUG
        return defaults.string(forKey: AppConstants.detailScrollDefaultsKey).flatMap(WorkoutDetailSection.init(rawValue:))
        #else
        return nil
        #endif
    }
}
