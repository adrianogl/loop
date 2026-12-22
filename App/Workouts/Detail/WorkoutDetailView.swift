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
    @State private var showsScoreCriteria = false
    @State private var showsZones = false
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
    private func content(_ model: WorkoutDetailModel, proxy: ScrollViewProxy) -> some View {
        if let summary = model.summary {
            if model.isRun {
                SummaryHeader(
                    summary: summary, weather: model.weather, score: model.score?.value, scorePending: model.scorePending, withoutWind: model.scoreWithoutWind,
                    headline: model.evolutionText, perfectLine: model.perfectLine, activityId: activityId,
                    isFreeRun: model.isFreeRun, freeRunHeadline: model.freeRunHeadline
                )
                .padding(.top, DSSpacing.s2)
                runSections(model, proxy: proxy)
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
    private func runSections(_ model: WorkoutDetailModel, proxy: ScrollViewProxy) -> some View {
        let plannedRow = WorkoutPrescriptionBuilder.plannedRow(model.localDay.flatMap(app.trainer.row(for:)), row: app.trainer.row(for:))
        let difficulty = plannedRow.flatMap { $0.run?.activityId == activityId ? app.trainer.difficulty(for: $0) : nil }
        let prescription = WorkoutPrescriptionBuilder.prescription(row: plannedRow, activityId: activityId, isRun: model.isRun, doneMeters: model.meters)
        let comparedPlan = planCheck.flatMap { $0.comparison.isEmpty ? nil : $0 }
        let hasPlanDay = prescription != nil || difficulty != nil || comparedPlan != nil
        let groups = availableGroups(model, hasPlanDay: hasPlanDay)
        VStack(alignment: .leading, spacing: TodayConstants.rowSpacing) {
            summarySection(model)
            if groups.count > 1 {
                groupChips(groups, isFreeRun: !hasPlanDay && !model.hasPrescription, proxy: proxy)
                    .padding(.top, DSSpacing.s2)
            }
            if groups.contains(.planGroup) {
                planGroup(model, hasPlanDay: hasPlanDay) {
                    WorkoutPlanDayCard(
                        prescription: prescription, bands: app.trainer.planZones.bands, plan: comparedPlan,
                        difficulty: difficulty, weather: model.weather, onShowDay: onShowPlanned
                    )
                }
            }
            if groups.contains(.effortGroup) { effortGroup(model) }
            if groups.contains(.routeGroup) { routeGroup(model) }
            if groups.contains(.historyGroup) { historyGroup(model) }
            if model.chatContext != nil {
                chatButton
                    .padding(.top, 8)
            }
        }
    }

    @ViewBuilder
    private func summarySection(_ model: WorkoutDetailModel) -> some View {
        section(WorkoutDetailConstants.analysisTitle)
        WorkoutAnalysisCard(summary: model.analysisSummary, activityId: activityId, goalEntries: goalEntries, aboveExpected: model.aboveExpected, extraFacts: WorkoutCoachFacts.facts(model, goals: goalEntries, plan: planCheck), showsLabel: false)
        if !model.freeRunLanes.isEmpty {
            FreeRunEfficiencyCard(lanes: model.freeRunLanes)
        }
        if !model.recordHits.isEmpty {
            section(RecordText.section(model.recordHits.count))
            WorkoutRecordsCard(hits: model.recordHits, steps: model.recordSteps, activityId: activityId)
        }
        if model.scorePending == nil, let score = model.score, !model.scoreRows.isEmpty {
            scoreCriteria(value: score.value, rows: model.scoreRows)
        }
    }

    private func scoreCriteria(value: Int, rows: [ScoreRowData]) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup {
                Button {
                    withAnimation(.snappy) { showsScoreCriteria.toggle() }
                } label: {
                    DSLane(title: WorkoutDetailConstants.scoreDisclosureTitle) {
                        CardDisclosure(expanded: showsScoreCriteria)
                    }
                }
                .buttonStyle(.cardLink)
                .accessibilityAddTraits(showsScoreCriteria ? .isSelected : [])
            }
            if showsScoreCriteria {
                ScoreSummaryCard(value: value, rows: rows, showsLabel: false)
            }
        }
    }

    private func availableGroups(_ model: WorkoutDetailModel, hasPlanDay: Bool) -> [WorkoutDetailSection] {
        var groups: [WorkoutDetailSection] = []
        if hasPlanDay || !model.blocks.isEmpty || model.structureMissing { groups.append(.planGroup) }
        if model.effort != nil || model.ruler != nil || !model.zoneShares.isEmpty || model.trainingEffect != nil { groups.append(.effortGroup) }
        if !model.route.isEmpty || model.courseReview != nil { groups.append(.routeGroup) }
        if (model.comparison != nil && !model.comparisonRows.isEmpty) || !goalEntries.isEmpty { groups.append(.historyGroup) }
        return groups
    }

    private func groupChips(_ groups: [WorkoutDetailSection], isFreeRun: Bool, proxy: ScrollViewProxy) -> some View {
        let C = WorkoutDetailConstants.self
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: C.chipSpacing) {
                ForEach(groups, id: \.self) { group in
                    DSFilterChip(title: group == .planGroup && isFreeRun ? C.sectionSplits : C.groupChips[group] ?? "") {
                        withAnimation(.snappy) { proxy.scrollTo(group, anchor: .top) }
                    }
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private func planGroup(_ model: WorkoutDetailModel, hasPlanDay: Bool, @ViewBuilder card: () -> some View) -> some View {
        let C = WorkoutDetailConstants.self
        if hasPlanDay {
            groupTitle(C.groupPlan).id(WorkoutDetailSection.planGroup)
            card()
            if !model.blocks.isEmpty || model.structureMissing {
                section(model.hasPrescription ? C.sectionBlocks : C.sectionSplits)
                    .id(WorkoutDetailSection.blocks)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                groupTitle(model.hasPrescription ? C.sectionBlocks : C.sectionSplits)
                    .id(WorkoutDetailSection.blocks)
            }
            .id(WorkoutDetailSection.planGroup)
        }
        if model.structureMissing {
            DSStatusLine(tone: .attention, title: C.structureMissingTitle, text: C.structureMissingText)
        }
        if !model.blocks.isEmpty {
            BlocksSection(blocks: model.blocks, bars: model.bars, kilometers: model.kilometers, kilometerBars: model.kilometerBars, showsTarget: model.hasPrescription, workoutName: model.workoutName)
        }
    }

    @ViewBuilder
    private func effortGroup(_ model: WorkoutDetailModel) -> some View {
        let C = WorkoutDetailConstants.self
        groupTitle(SessionEffortConstants.title).id(WorkoutDetailSection.effortGroup)
        if let effort = model.effort {
            SessionEffortSection(review: effort)
        }
        if model.ruler != nil || !model.zoneShares.isEmpty {
            zonesDetail(model).id(WorkoutDetailSection.zones)
        }
        if let effect = model.trainingEffect {
            section(C.effectTitle)
            TrainingEffectCard(effect: effect, showsLabel: false)
        }
    }

    private func zonesDetail(_ model: WorkoutDetailModel) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            DSLaneGroup {
                Button {
                    withAnimation(.snappy) { showsZones.toggle() }
                } label: {
                    DSLane(title: SessionEffortConstants.zonesDisclosure) {
                        CardDisclosure(expanded: showsZones)
                    }
                }
                .buttonStyle(.cardLink)
                .accessibilityAddTraits(showsZones ? .isSelected : [])
            }
            if showsZones {
                DSSectionTitle(WorkoutDetailConstants.sectionZones)
                if let ruler = model.ruler {
                    ZoneRuler(data: ruler)
                } else {
                    ZonesBar(shares: model.zoneShares)
                }
            }
        }
    }

    @ViewBuilder
    private func routeGroup(_ model: WorkoutDetailModel) -> some View {
        groupTitle(WorkoutDetailConstants.groupRoute).id(WorkoutDetailSection.routeGroup)
        if !model.route.isEmpty {
            RouteMapView(
                route: model.route, altitude: model.altitude, savedCourseName: savedCourseName,
                onSaveCourse: model.track.count > 1 ? {
                    saveOptions = CourseSave.options(track: model.track)
                    savesCourse = true
                } : nil
            )
            .id(WorkoutDetailSection.route)
        }
        if let review = model.courseReview {
            section(CourseReviewText.section)
            CourseTargetsCard(review: review)
        }
    }

    @ViewBuilder
    private func historyGroup(_ model: WorkoutDetailModel) -> some View {
        let C = WorkoutDetailConstants.self
        groupTitle(C.groupHistory).id(WorkoutDetailSection.historyGroup)
        if model.comparison != nil, !model.comparisonRows.isEmpty {
            subsection(C.sectionComparison).id(WorkoutDetailSection.comparison)
            ComparisonSection(
                title: C.comparisonHeader,
                rows: model.comparisonRows,
                evolution: model.evolutionText,
                evolutionOnDevice: model.reading.evolutionOnDevice,
                notice: model.comparisonNotice,
                showsTarget: model.hasPrescription
            )
        }
        if !goalEntries.isEmpty {
            section(C.sectionGoal)
            WorkoutGoalCard(entries: goalEntries, showsLabel: false)
        }
    }

    private func load() async {
        let analysis = await WorkoutAnalysisStore.load(activityId: activityId, container: context.container)
        let loaded = WorkoutDetailModel(activityId: activityId, context: context, analysis: analysis)
        loaded.updateEffort(paces: app.trainer.planZones.paces)
        model = loaded
        goalEntries = WorkoutGoalCheck.entries(activityId: activityId, blocks: loaded.blocks, context: context)
        planCheck = await loadPlanCheck()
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

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop - TodayConstants.rowSpacing)
            .padding(.bottom, DSSpacing.sectionBottom - TodayConstants.rowSpacing)
    }

    private func subsection(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.bottom, DSSpacing.sectionBottom - TodayConstants.rowSpacing)
    }

    private func groupTitle(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .foregroundStyle(BrandColors.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, WorkoutDetailConstants.groupTop - TodayConstants.rowSpacing)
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
