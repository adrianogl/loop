import GarminAPI
import SwiftData
import SwiftUI
import LoopCore

struct WorkoutDetailView: View {
    let activityId: Int64
    var onShowPlanned: (() -> Void)? = nil
    @Environment(\.modelContext) private var context
    @State private var model: WorkoutDetailModel?
    @State private var showsShare = false
    @State private var planCheck: PlannedBriefing?
    @State private var goalEntries: [WorkoutGoalEntry] = []
    @State private var showsChat = false
    @State private var stravaSending = false
    @State private var stravaFeedback: StravaSendResult?
    @State private var confirmsDelete = false
    @State private var savesCourse = false
    @State private var saveOptions: CourseSaveOptions?
    @State private var savedCourseName: String?
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let model {
                        content(model)
                    } else {
                        BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.vertical, 24)
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.bottom, 32)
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
        .toolbar {
            if model?.isRun == true, model?.shareSource != nil || app.strava.status.connected {
                ToolbarItem(placement: .topBarTrailing) { actionsMenu }
            }
        }
        .task(id: activityId) {
            await load()
        }
        .onChange(of: app.dataToken) {
            guard model?.scorePending != nil else { return }
            Task { await load() }
        }
        .activityDeletion(activityId, isPresented: $confirmsDelete)
        .safeAreaInset(edge: .bottom) {
            if let stravaFeedback {
                ActivityDeleteFailureBar(tone: stravaFeedback.isSuccess ? .good : .attention, text: stravaFeedback.message) { self.stravaFeedback = nil }
            }
        }
        .sheet(isPresented: $savesCourse) {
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
        .sheet(isPresented: $showsChat) {
            if let context = model?.chatContext {
                WorkoutChatSheet(activityId: activityId, context: context, autoQuestion: Self.debugChatQuestion())
                    .presentationSizing(.page)
            }
        }
        .sheet(isPresented: $showsShare) {
            if let source = model?.shareSource {
                ShareStudioView(source: source)
                    .presentationSizing(.page)
            }
        }
    }

    @ViewBuilder
    private func content(_ model: WorkoutDetailModel) -> some View {
        if let summary = model.summary {
            if model.isRun {
                SummaryHeader(
                    summary: summary, weather: model.weather, score: model.score?.value, scorePending: model.scorePending,
                    headline: model.evolutionText, perfectLine: model.perfectLine, activityId: activityId,
                    isFreeRun: model.isFreeRun, freeRunHeadline: model.freeRunHeadline
                )
                .padding(.top, DSSpacing.s2)
                runSections(model)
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

    @ViewBuilder
    private func runSections(_ model: WorkoutDetailModel) -> some View {
        VStack(alignment: .leading, spacing: TodayConstants.rowSpacing) {
            let C = WorkoutDetailConstants.self
            howItWent(model)
            let plannedRow = WorkoutPrescriptionBuilder.plannedRow(model.localDay.flatMap(app.trainer.row(for:)), row: app.trainer.row(for:))
            if let plannedRow, plannedRow.run?.activityId == activityId, let difficulty = app.trainer.difficulty(for: plannedRow) {
                section(TrainerDifficultyConstants.sectionTitle)
                TrainerDifficultyDoneBlock(difficulty: difficulty, weather: model.weather)
            }
            if let prescription = WorkoutPrescriptionBuilder.prescription(row: plannedRow, activityId: activityId, isRun: model.isRun, doneMeters: model.meters) {
                section(WorkoutPrescriptionText.sectionTitle)
                WorkoutPrescriptionCard(prescription: prescription, bands: app.trainer.planZones.bands, onShowDay: onShowPlanned)
            }
            if !model.recordHits.isEmpty {
                section(RecordText.section(model.recordHits.count))
                WorkoutRecordsCard(hits: model.recordHits, steps: model.recordSteps, activityId: activityId)
            }
            if !goalEntries.isEmpty {
                section(C.sectionGoal)
                WorkoutGoalCard(entries: goalEntries, showsLabel: false)
            }
            if !model.blocks.isEmpty || model.structureMissing {
                section(model.hasPrescription ? C.sectionBlocks : C.sectionSplits)
                    .id(WorkoutDetailSection.blocks)
            }
            if model.structureMissing {
                DSStatusLine(tone: .attention, title: C.structureMissingTitle, text: C.structureMissingText)
            }
            if !model.blocks.isEmpty {
                BlocksSection(blocks: model.blocks, bars: model.bars, kilometers: model.kilometers, kilometerBars: model.kilometerBars, showsTarget: model.hasPrescription)
            }
            if !model.heartRate.isEmpty {
                section(C.sectionHeartRate).id(WorkoutDetailSection.heartRate)
                HeartRateChart(series: model.heartRate, bands: model.zoneBands, spans: model.activeSpans)
            }
            if let ruler = model.ruler {
                section(C.sectionZones).id(WorkoutDetailSection.zones)
                ZoneRuler(data: ruler)
            } else if !model.zoneShares.isEmpty {
                section(C.sectionZones).id(WorkoutDetailSection.zones)
                ZonesBar(shares: model.zoneShares)
            }
            if !model.route.isEmpty {
                section(C.sectionRoute).id(WorkoutDetailSection.route)
                RouteMapView(
                    route: model.route, altitude: model.altitude, savedCourseName: savedCourseName,
                    onSaveCourse: model.track.count > 1 ? {
                        saveOptions = CourseSave.options(track: model.track)
                        savesCourse = true
                    } : nil
                )
            }
            if let review = model.courseReview {
                section(CourseReviewText.section)
                CourseTargetsCard(review: review)
            }
            if model.comparison != nil, !model.comparisonRows.isEmpty {
                section(C.sectionComparison).id(WorkoutDetailSection.comparison)
                ComparisonSection(
                    title: C.comparisonHeader,
                    rows: model.comparisonRows,
                    evolution: model.evolutionText,
                    evolutionOnDevice: model.reading.evolutionOnDevice,
                    notice: model.comparisonNotice,
                    showsTarget: model.hasPrescription
                )
            }
            if model.chatContext != nil {
                chatButton
                    .padding(.top, 8)
            }
        }
    }

    @ViewBuilder
    private func howItWent(_ model: WorkoutDetailModel) -> some View {
        let C = WorkoutDetailConstants.self
        if model.scorePending == nil, let score = model.score, !model.scoreRows.isEmpty {
            ScoreSummaryCard(value: score.value, rows: model.scoreRows)
        }
        if !model.freeRunLanes.isEmpty {
            FreeRunEfficiencyCard(lanes: model.freeRunLanes)
        }
        if let effect = model.trainingEffect {
            TrainingEffectCard(effect: effect)
        }
        if let comparison = planCheck, !comparison.comparison.isEmpty {
            PlanComparisonCard(rows: comparison.comparison, note: comparison.comparisonNote, title: C.sectionPlan)
        }
        section(C.analysisTitle)
        WorkoutAnalysisCard(summary: model.analysisSummary, activityId: activityId, goalEntries: goalEntries, aboveExpected: model.aboveExpected, extraFacts: WorkoutCoachFacts.facts(model, goals: goalEntries, plan: planCheck), showsLabel: false)
    }

    private func load() async {
        let analysis = await WorkoutAnalysisStore.load(activityId: activityId, container: context.container)
        let loaded = WorkoutDetailModel(activityId: activityId, context: context, analysis: analysis)
        model = loaded
        goalEntries = WorkoutGoalCheck.entries(activityId: activityId, blocks: loaded.blocks, context: context)
        planCheck = await loadPlanCheck()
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

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop - TodayConstants.rowSpacing)
            .padding(.bottom, DSSpacing.sectionBottom - TodayConstants.rowSpacing)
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

    private func loadPlanCheck() async -> PlannedBriefing? {
        guard let model, model.hasPrescription, let iso = model.localDay, let day = Day(iso: iso),
              let done = model.completedCheck, let client = app.garminAccount.client,
              let plan = (try? await PlannedWorkouts.fetch(client: client, from: day, through: day, ignoring: TrainerSendStore().settings().ignoredProviders))?.first else { return nil }
        let input = PlannedBriefingLoader.input(plan: plan, week: [plan], context: context, today: day, weeklyGoalKm: 0, course: nil)
        return PlannedBriefingBuilder.briefing(BriefingInput(
            plan: input.plan, today: input.today, similar: input.similar, readiness: input.readiness,
            weekDoneKm: input.weekDoneKm, weekPlannedKm: input.weekPlannedKm, weekGoalKm: input.weekGoalKm,
            daysSinceHard: input.daysSinceHard, race: input.race, course: nil, completed: done, goals: input.goals
        ))
    }

    private var chatButton: some View {
        AskIntelligenceLink(title: WorkoutChatConstants.ask, isPrimary: true) { showsChat = true }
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
