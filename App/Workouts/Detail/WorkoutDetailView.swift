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
    @State private var planCheck: PlannedBriefing?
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
        .toolbar {
            if model?.isRun == true, model?.shareSource != nil || app.strava.status.connected {
                ToolbarItem(placement: .topBarTrailing) { actionsMenu }
            }
        }
        .task(id: activityId) {
            await load()
            await refreshMissingWeather()
        }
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
        let plannedRow = WorkoutPrescriptionBuilder.plannedRow(model.localDay.flatMap(app.trainer.row(for:)), row: app.trainer.row(for:))
        let planned = WorkoutPrescriptionBuilder.workout(row: plannedRow, activityId: activityId, isRun: model.isRun)
        let difficulty = plannedRow.flatMap { $0.run?.activityId == activityId ? app.trainer.difficulty(for: $0) : nil }
        let blocksResult = SummaryHeaderText.blocksResult(model.blocks)
        let effortHeadline = model.effort.flatMap(SessionEffortText.headline)
        return VStack(alignment: .leading, spacing: DSSpacing.s4) {
            SummaryHeadline(
                title: summary.title, score: model.score?.value, result: blocksResult ?? effortHeadline ?? model.evolutionText,
                perfectLine: model.perfectLine, freeRunHeadline: model.freeRunHeadline
            )
            DSTwoColumns {
                SummaryHeader(
                    summary: summary, weather: model.weather, score: model.score?.value, scorePending: model.scorePending, withoutWind: model.scoreWithoutWind,
                    activityId: activityId, isFreeRun: model.isFreeRun, difficulty: difficulty, plannedMeters: planned?.totalMeters
                )
                analysis(model, plannedMeters: planned?.totalMeters)
                planLink(planned)
                let groups = availableGroups(model)
                if groups.count > 1, width < DSTwoColumnsConstants.minimumWidth {
                    groupChips(groups, hasPrescription: model.hasPrescription, proxy: proxy)
                }
                planCheckGroup
                blocksGroup(model)
            } trailing: {
                effortGroup(model, showsHeadline: model.freeRunHeadline != nil || (blocksResult != nil && model.effort?.kind != .differentBlocks))
                routeGroup(model)
                historyGroup(model)
                if model.chatContext != nil { chatButton }
            }
        }
    }

    @ViewBuilder
    private func analysis(_ model: WorkoutDetailModel, plannedMeters: Double?) -> some View {
        WorkoutAnalysisCard(
            summary: model.analysisSummary, activityId: activityId, goalEntries: goalEntries, aboveExpected: model.aboveExpected,
            plannedMeters: plannedMeters,
            extraFacts: WorkoutCoachFacts.facts(model, goals: goalEntries, plan: planCheck)
        )
        if !model.freeRunLanes.isEmpty { FreeRunEfficiencyCard(lanes: model.freeRunLanes) }
        if model.scorePending == nil, let score = model.score, !model.scoreRows.isEmpty {
            DSFold(title: WorkoutDetailConstants.scoreDisclosureTitle, detail: "\(score.value)") {
                ScoreSummaryCard(rows: model.scoreRows)
            }
        }
    }

    @ViewBuilder
    private func planLink(_ planned: TrainerWorkout?) -> some View {
        if onShowPlanned == nil, let planned {
            DSLaneGroup {
                NavigationLink { TrainerDayView(iso: planned.day.iso) } label: { DSLaneLink(title: WorkoutPrescriptionText.dayLink) }
                    .buttonStyle(.cardLink)
            }
        }
    }

    private func availableGroups(_ model: WorkoutDetailModel) -> [WorkoutDetailSection] {
        var groups: [WorkoutDetailSection] = []
        if !model.blocks.isEmpty || model.structureMissing { groups.append(.blocks) }
        if hasEffort(model) { groups.append(.effortGroup) }
        if hasRoute(model) { groups.append(.routeGroup) }
        if hasHistory(model) { groups.append(.historyGroup) }
        return groups
    }

    private func hasEffort(_ model: WorkoutDetailModel) -> Bool {
        model.effort != nil || model.ruler != nil || !model.zoneShares.isEmpty || model.trainingEffect != nil
    }

    private func hasRoute(_ model: WorkoutDetailModel) -> Bool {
        !model.route.isEmpty || model.courseReview != nil || !stops.isEmpty
    }

    private func hasHistory(_ model: WorkoutDetailModel) -> Bool {
        (model.comparison != nil && !model.comparisonRows.isEmpty) || !goalEntries.isEmpty || !model.recordHits.isEmpty
    }

    private func groupChips(_ groups: [WorkoutDetailSection], hasPrescription: Bool, proxy: ScrollViewProxy) -> some View {
        let C = WorkoutDetailConstants.self
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: C.chipSpacing) {
                ForEach(groups, id: \.rawValue) { group in
                    DSFilterChip(title: group == .blocks && !hasPrescription ? C.sectionSplits : C.groupChips[group] ?? "") {
                        withAnimation(.snappy) { proxy.scrollTo(group, anchor: .top) }
                    }
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private var planCheckGroup: some View {
        if let planCheck, !planCheck.comparison.isEmpty {
            PlanComparisonCard(rows: planCheck.comparison, note: planCheck.comparisonNote, title: WorkoutDetailConstants.sectionPlan)
                .id(WorkoutDetailSection.plan)
        }
    }

    @ViewBuilder
    private func blocksGroup(_ model: WorkoutDetailModel) -> some View {
        let C = WorkoutDetailConstants.self
        if !model.blocks.isEmpty || model.structureMissing {
            DSSectionTitle(
                model.hasPrescription ? C.sectionBlocks : C.sectionSplits,
                trailing: model.bars.contains { $0.metric == .speed } ? C.fasterHint : nil
            )
            .padding(.top, DSSpacing.s2)
            .id(WorkoutDetailSection.blocks)
        }
        if model.structureMissing {
            DSStatusLine(tone: .attention, title: C.structureMissingTitle, text: C.structureMissingText)
        }
        if !model.blocks.isEmpty {
            BlocksSection(blocks: model.blocks, bars: model.bars, kilometers: model.kilometers, showsTarget: model.hasPrescription, workoutName: model.workoutName)
        }
    }

    @ViewBuilder
    private func effortGroup(_ model: WorkoutDetailModel, showsHeadline: Bool) -> some View {
        if hasEffort(model) {
            groupTitle(SessionEffortConstants.title).id(WorkoutDetailSection.effortGroup)
            if let effort = model.effort {
                SessionEffortSection(review: effort, showsHeadline: showsHeadline)
            }
            if let effect = model.trainingEffect { TrainingEffectCard(effect: effect) }
            if model.ruler != nil || !model.zoneShares.isEmpty {
                DSFold(title: SessionEffortConstants.zonesDisclosure) {
                    VStack(alignment: .leading, spacing: DSSpacing.s4) {
                        DSSectionTitle(WorkoutDetailConstants.sectionZones)
                        if let ruler = model.ruler {
                            ZoneRuler(data: ruler)
                        } else {
                            ZonesBar(shares: model.zoneShares)
                        }
                    }
                }
                .id(WorkoutDetailSection.zones)
            }
        }
    }

    @ViewBuilder
    private func routeGroup(_ model: WorkoutDetailModel) -> some View {
        if hasRoute(model) {
            groupTitle(WorkoutDetailConstants.groupRoute, trailing: RouteStopsText.summary(stops)).id(WorkoutDetailSection.routeGroup)
            if model.route.isEmpty {
                RouteStopsList(stops: stops)
            } else {
                RouteMapView(
                    route: model.route, altitude: model.altitude, meters: model.meters, stops: stops, savedCourseName: savedCourseName,
                    onSaveCourse: model.track.count > 1 ? {
                        saveOptions = CourseSave.options(track: model.track)
                        savesCourse = true
                    } : nil
                )
                .id(WorkoutDetailSection.route)
            }
            if let review = model.courseReview {
                DSSectionTitle(CourseReviewText.section)
                CourseTargetsCard(review: review)
            }
        }
    }

    @ViewBuilder
    private func historyGroup(_ model: WorkoutDetailModel) -> some View {
        let C = WorkoutDetailConstants.self
        if hasHistory(model) {
            groupTitle(C.groupHistory).id(WorkoutDetailSection.historyGroup)
            if !goalEntries.isEmpty { WorkoutGoalCard(entries: goalEntries) }
            if !model.recordHits.isEmpty {
                DSSectionTitle(RecordText.section(model.recordHits.count))
                WorkoutRecordsCard(hits: model.recordHits, steps: model.recordSteps, activityId: activityId)
            }
            if model.comparison != nil, !model.comparisonRows.isEmpty {
                DSSectionTitle(C.sectionComparison).id(WorkoutDetailSection.comparison)
                ComparisonSection(
                    title: C.comparisonHeader,
                    rows: model.comparisonRows,
                    evolution: model.evolutionText,
                    evolutionOnDevice: model.reading.evolutionOnDevice,
                    notice: model.comparisonNotice,
                    showsTarget: model.hasPrescription
                )
            }
        }
    }

    private func load() async {
        let analysis = await WorkoutAnalysisStore.load(activityId: activityId, container: context.container)
        let loaded = WorkoutDetailModel(activityId: activityId, context: context, analysis: analysis)
        loaded.updateEffort(paces: app.trainer.planZones.paces)
        model = loaded
        goalEntries = WorkoutGoalCheck.entries(activityId: activityId, blocks: loaded.blocks, context: context)
        async let plan = loadPlanCheck()
        if loaded.isRun {
            let found = await WorkoutStopsLoader.load(activityId: activityId, container: context.container)
            if !Task.isCancelled { stops = found }
        }
        planCheck = await plan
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

    private func groupTitle(_ title: String, trailing: String? = nil) -> some View {
        DSSectionTitle(title, trailing: trailing).padding(.top, DSSpacing.s2)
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
