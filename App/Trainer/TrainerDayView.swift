import Insights
import Storage
import SwiftUI
import LoopCore

struct TrainerDayView: View {
    @Environment(AppModel.self) private var app
    let iso: String
    @Environment(\.isInWeekSplit) private var isInWeekSplit
    var onShowDone: ((Int64) -> Void)? = nil
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0
    @AppStorage(GelPreferenceConstants.gramsDefaultsKey) private var gelGrams = GelPreferenceConstants.defaultGrams
    @State private var adjust: TrainerAdjustEntry?
    @State private var choosingCourse = false
    @State private var creatingCourse = false
    @State private var showsCourseMap = false
    @State private var pickingDone: TrainerWeekSuggestion?
    @State private var width: CGFloat = 0
    @State private var dayBriefing: TrainerDayBriefing?
    @State private var dayReview: TrainerDayReview?
    @State private var suggestion: CourseSuggestion?
    @State private var showsChat = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let row = app.trainer.visibleRow(for: iso) {
                    content(row)
                } else if app.trainer.isHiddenDay(iso) {
                    Text(TrainerVisibleWeekText.hiddenDay).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { max($0.size.width - BrandConstants.screenPadding * 2, 0) } action: { width = $0 }
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(Day(iso: iso).map(TrainerText.longDate) ?? "")
        .task(id: briefingRequest) { await loadBriefing() }
        .task(id: reviewRequest) { loadReview() }
        .dsModal(isPresented: $showsChat) {
            if let dayBriefing {
                WorkoutChatSheet(activityId: dayBriefing.chatId, context: dayBriefing.chat, store: .planned)
                    .presentationSizing(.page)
            }
        }
        .dsModal(item: $adjust) { TrainerAdjustView(entry: $0) }
        .dsModal(item: $pickingDone) { TrainerWeekSuggestionView(suggestion: $0) }
        .navigationDestination(isPresented: $creatingCourse) {
            CourseEditorView { creatingCourse = false }
        }
        .dsModal(isPresented: $showsCourseMap, style: .cover) {
            if let row = app.trainer.visibleRow(for: iso), let course = app.trainer.resolvedCourse(for: row.workout) {
                CourseMapPage(resolved: course, workout: CourseResolver.coursed(row.workout, course))
            }
        }
        .dsModal(isPresented: $choosingCourse) {
            if let day = Day(iso: iso), let row = app.trainer.visibleRow(for: iso) {
                CourseDayPickerSheet(day: day, resolvedId: app.trainer.resolvedCourse(for: row.workout)?.course.id)
            }
        }
    }

    @ViewBuilder
    private func content(_ row: TrainerDayRow) -> some View {
        let course = row.run == nil && row.hosted == nil ? app.trainer.resolvedCourse(for: row.workout) : nil
        let workout = row.workout
        let adjusted = CourseResolver.coursed(workout, course)
        let difficulty = app.trainer.difficulty(for: row)
        let explanation = difficulty.flatMap { TrainerDifficultyText.loadExplanation($0, isHills: workout.variant == .hills) }
        let briefing = briefing(row)
        let review = review(row)
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSAnswerHeadline(primary: TrainerDayScreenText.headline(workout, today: app.trainer.currentDay), secondary: TrainerDayScreenText.summary(row))
            if let context = context(row, workout: workout) {
                context.font(.footnote)
            }
            if let note = TrainerText.otherDayNote(row.workout, run: row.run, hosted: row.hosted) {
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if let note = workout.note, !note.isEmpty {
                Text(TrainerText.notePrefix + TrainerDayScreenText.labelSeparator + note).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
        if workout.kind == .off {
            restDay(row, workout: workout)
        } else if isWide {
            TrainerDayNumbers(difficulty: difficulty, items: numbers(adjusted), isWide: true, loadZone: loadZone(workout), explanation: explanation)
            if !adjusted.steps.isEmpty, !hasSingleStage(adjusted, course: course) { chart(adjusted, course: course) }
            DSTwoColumns(minimumWidth: columnsWidth) {
                stages(adjusted, course: course, progression: briefing?.progression)
                if let review { comparison(row, review: review) }
                expected(briefing, review: review)
                equipment(row, workout: adjusted, course: course)
                if let briefing { cautions(briefing) }
            } trailing: {
                why(workout)
                if showsLanes(row, course: course) { lanes(row, course: course) }
                if let briefing { closing(briefing) }
                if let review { PlannedPreviousSection(briefing: review.briefing) }
                actions(row)
                if briefing != nil { ask }
            }
        } else if isInWeekSplit {
            TrainerDayNumbers(difficulty: difficulty, items: numbers(adjusted), isWide: true, loadZone: loadZone(workout), explanation: explanation)
            if !adjusted.steps.isEmpty, !hasSingleStage(adjusted, course: course) { chart(adjusted, course: course) }
            stages(adjusted, course: course, progression: briefing?.progression)
            if let review {
                comparison(row, review: review)
                expected(briefing, review: review)
            } else {
                actions(row)
            }
            if briefing != nil { ask }
            why(workout)
            if review == nil { expected(briefing, review: nil) }
            equipment(row, workout: adjusted, course: course)
            if showsLanes(row, course: course) { lanes(row, course: course) }
            if let briefing {
                cautions(briefing)
                closing(briefing)
            }
            if let review {
                PlannedPreviousSection(briefing: review.briefing)
                actions(row)
            }
        } else {
            TrainerDayNumbers(difficulty: difficulty, items: numbers(adjusted), isWide: false, explanation: explanation)
            if !adjusted.steps.isEmpty {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    DSSectionTitle(hasSingleStage(adjusted, course: course) ? TrainerDayScreenText.singleStepTitle : TrainerDayScreenText.stepsTitle)
                    if !hasSingleStage(adjusted, course: course) { chart(adjusted, course: course) }
                    stages(adjusted, course: course, progression: briefing?.progression)
                }
            }
            if let review { comparison(row, review: review) }
            expected(briefing, review: review)
            equipment(row, workout: adjusted, course: course)
            if showsLanes(row, course: course) {
                lanes(row, course: course)
                why(workout)
            } else if review != nil {
                why(workout)
            } else {
                why(workout)
                    .padding(.top, DSSpacing.s4)
                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
            if let briefing {
                cautions(briefing)
                closing(briefing)
            }
            if let review { PlannedPreviousSection(briefing: review.briefing) }
            actions(row)
            if briefing != nil { ask }
        }
    }

    private var columnsWidth: CGFloat { TrainerWeekSplitRule.twoColumnsWidth(inSplit: isInWeekSplit) }
    private var isWide: Bool { width >= columnsWidth }

    private func loadZone(_ workout: TrainerWorkout) -> Int? {
        isInWeekSplit ? TrainerZones.mainZone(of: workout) : nil
    }

    private func numbers(_ workout: TrainerWorkout) -> [DSStatItem] {
        TrainerDayScreenText.numbers(workout, estimate: app.trainer.timeEstimate(workout))
    }

    private func bars(_ workout: TrainerWorkout, course: ResolvedCourse?) -> [TrainerShapeBar] {
        course == nil ? TrainerText.shapeBars(workout.steps, in: workout) : CourseStructure.bars(workout.steps)
    }

    private func hasSingleStage(_ workout: TrainerWorkout, course: ResolvedCourse?) -> Bool {
        stepRows(workout, course: course).count == 1 && bars(workout, course: course).count <= 1
    }

    private func chart(_ workout: TrainerWorkout, course: ResolvedCourse?) -> some View {
        TrainerShapeChart(
            bars: bars(workout, course: course),
            height: isWide || isInWeekSplit ? TrainerStageConstants.wideChartHeight : TrainerStageConstants.chartHeight
        )
    }

    @ViewBuilder
    private func stages(_ workout: TrainerWorkout, course: ResolvedCourse?, progression: String?) -> some View {
        if !workout.steps.isEmpty {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                TrainerStageList(
                    rows: TrainerStageText.rows(stepRows(workout, course: course), bands: app.trainer.planZones.bands), hidesFirstLine: isWide || isInWeekSplit || hasSingleStage(workout, course: course)
                )
                if workout.steps.contains(where: \.isStrides) {
                    Text(workout.variant == .strides ? TodayConstants.stridesClosingNote : TodayConstants.stridesNote).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
                if let progression { PlannedFootnote(text: progression) }
            }
        }
    }

    @ViewBuilder
    private func cautions(_ briefing: PlannedBriefing) -> some View {
        PlannedAttentionSection(items: briefing.attention)
        PlannedPlanBSection(items: briefing.planB)
    }

    @ViewBuilder
    private func closing(_ briefing: PlannedBriefing) -> some View {
        PlannedPreviousSection(briefing: briefing)
        PlannedCarrySection(items: briefing.carry)
        PlannedRaceNoteSection(note: briefing.raceNote)
    }

    @ViewBuilder
    private var ask: some View {
        if WorkoutChatEngine.isAvailable {
            Button(PlannedViewConstants.ask) { showsChat = true }
                .buttonStyle(.ds(.text))
                .frame(maxWidth: .infinity)
        } else {
            AskIntelligenceLink(title: PlannedViewConstants.ask) { showsChat = true }
        }
    }

    private func expected(_ briefing: PlannedBriefing?, review: TrainerDayReview?) -> some View {
        PlannedExpectedSection(
            expected: review?.briefing.expected ?? briefing?.expected, title: review == nil ? PlannedViewConstants.expected : TrainerDayReviewConstants.expected
        )
    }

    private func comparison(_ row: TrainerDayRow, review: TrainerDayReview) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PlanDoneSection(table: review.table)
            if let run = row.run {
                DSLaneGroup {
                    workoutLink(run.activityId, sameDay: run.day == row.workout.day) {
                        DSLane(title: TrainerDayReviewConstants.showDone, showsChevron: true) { EmptyView() }
                    }
                }
            }
        }
    }

    private func review(_ row: TrainerDayRow) -> TrainerDayReview? {
        TrainerDayReviewLoader.isReviewable(row) && dayReview?.day == row.workout.day ? dayReview : nil
    }

    private var reviewRequest: TrainerDayReviewRequest? {
        guard let row = app.trainer.visibleRow(for: iso), TrainerDayReviewLoader.isReviewable(row), let run = row.run else { return nil }
        return TrainerDayReviewRequest(workout: row.workout, run: run, easyBand: app.trainer.easyPaceBand, dataToken: app.dataToken)
    }

    private func loadReview() {
        dayReview = reviewRequest.map {
            TrainerDayReviewLoader.load(
                $0, time: app.trainer.timeEstimate($0.workout), zones: app.trainer.planZones, context: modelContext, today: app.trainer.currentDay
            )
        }
    }

    private func showsRunLane(_ row: TrainerDayRow) -> Bool {
        row.run != nil && !TrainerDayReviewLoader.isReviewable(row)
    }

    private func briefing(_ row: TrainerDayRow) -> PlannedBriefing? {
        guard TrainerDayBriefingLoader.isUpcoming(row, today: app.trainer.currentDay), dayBriefing?.day == row.workout.day else { return nil }
        return dayBriefing?.briefing
    }

    private var briefingRequest: TrainerDayBriefingRequest? {
        let trainer = app.trainer
        guard let row = trainer.visibleRow(for: iso), TrainerDayBriefingLoader.isUpcoming(row, today: trainer.currentDay) else { return nil }
        return TrainerDayBriefingRequest(
            workout: row.workout, course: trainer.resolvedCourse(for: row.workout), canChange: changeEntry(row) != nil,
            week: TrainerDayBriefingLoader.pendingWeek(trainer.weekGroups, day: row.workout.day, today: trainer.currentDay),
            easyBand: trainer.easyPaceBand, weeklyGoalKm: weeklyGoal, dataToken: app.dataToken
        )
    }

    private func loadBriefing() async {
        guard let request = briefingRequest else {
            dayBriefing = nil
            return
        }
        suggestion = nil
        await rebuildBriefing(request)
        guard request.course == nil, let client = app.garminAccount.client else { return }
        let found = await PlannedCourseFinder.suggestion(client: client, plannedMeters: request.workout.totalMeters)
        guard let found, !Task.isCancelled else { return }
        suggestion = found
        await rebuildBriefing(request)
    }

    private func rebuildBriefing(_ request: TrainerDayBriefingRequest) async {
        let loaded = await TrainerDayBriefingLoader.load(
            request, suggestion: suggestion, time: app.trainer.timeEstimate(CourseResolver.coursed(request.workout, request.course)),
            zones: app.trainer.planZones, context: modelContext, today: app.trainer.currentDay
        )
        guard !Task.isCancelled else { return }
        dayBriefing = loaded
    }

    @ViewBuilder
    private func equipment(_ row: TrainerDayRow, workout: TrainerWorkout, course: ResolvedCourse?) -> some View {
        if row.run == nil, let gel = app.trainer.gelPlan(workout, run: row.run, grams: gelGrams) {
            DSSectionTitle(GelPlanText.sectionTitle(gel))
            GelSection(plan: gel)
        }
        if let course {
            CourseDayCard(resolved: course, onChange: { choosingCourse = true }, onExpand: { showsCourseMap = true })
        }
    }

    @ViewBuilder
    private func why(_ workout: TrainerWorkout) -> some View {
        if let reason = app.trainer.reason(for: workout) {
            TrainerWorkoutReason(reason: reason, method: workout.method)
        }
    }

    @ViewBuilder
    private func restDay(_ row: TrainerDayRow, workout: TrainerWorkout) -> some View {
        if !workout.rationale.isEmpty {
            Text(workout.rationale).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
        }
        if showsLanes(row, course: nil) { lanes(row, course: nil) }
        actions(row)
    }

    @ViewBuilder
    private func actions(_ row: TrainerDayRow) -> some View {
        if let entry = changeEntry(row) {
            VStack(spacing: DSSpacing.s2) {
                Button(TrainerDayScreenText.changeButton) { adjust = entry }.buttonStyle(.ds(.primary))
                Text(TrainerDayScreenText.changeHint).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, DSSpacing.s2)
        } else if app.trainer.canChangeDone(row) {
            VStack(spacing: DSSpacing.s2) {
                Button(TrainerDoneSwapText.dayButton) { pickingDone = .pickDone(row.workout.day) }.buttonStyle(.ds(.secondary))
                Text(TrainerDoneSwapText.dayHint).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, DSSpacing.s2)
        }
    }

    private func showsLanes(_ row: TrainerDayRow, course: ResolvedCourse?) -> Bool {
        canChooseCourse(row, course: course) || !shownStrength(row).isEmpty || showsRunLane(row)
    }

    private func shownStrength(_ row: TrainerDayRow) -> [TrainerStrengthLine] {
        isInWeekSplit ? [] : row.strength
    }

    private func canChooseCourse(_ row: TrainerDayRow, course: ResolvedCourse?) -> Bool {
        course == nil && row.run == nil && row.hosted == nil && CourseResolver.type(of: row.workout) != nil
    }

    private func lanes(_ row: TrainerDayRow, course: ResolvedCourse?) -> some View {
        DSLaneGroup {
            if canChooseCourse(row, course: course) {
                let isEmpty = app.trainer.courseLibrary.courses.isEmpty
                Button { if isEmpty { creatingCourse = true } else { choosingCourse = true } } label: {
                    DSLane(title: CourseText.sectionTitle, detail: app.trainer.lacksHill(row.workout) ? CourseText.noHill : nil, value: isEmpty ? CourseEditorText.createShort : CourseText.rowValueNone, style: .text, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
            ForEach(shownStrength(row)) { line in
                strengthLane(line)
            }
            if showsRunLane(row), let run = row.run {
                workoutLink(run.activityId, sameDay: run.day == row.workout.day) {
                    DSLane(title: TrainerText.doneTitle, detail: TrainerDayScreenText.run(run), value: TrainerText.distance(run.meters), showsChevron: true)
                }
            }
        }
    }

    private func changeEntry(_ row: TrainerDayRow) -> TrainerAdjustEntry? {
        let day = row.workout.day
        if app.trainer.canEdit(row) { return TrainerAdjustEntry(day: day) }
        guard row.run == nil else { return nil }
        return app.trainer.changeableDays().contains(day) ? TrainerAdjustEntry(day: day, chip: .changeDay) : nil
    }

    private func stepRows(_ workout: TrainerWorkout, course: ResolvedCourse?) -> [TrainerStepRow] {
        course.map { CourseStructure.rows(workout, route: $0.route, bands: app.trainer.planZones.bands, outside: $0.hill?.outside != nil) } ?? TrainerText.stepRows(workout)
    }

    private func isMoved(_ row: TrainerDayRow) -> Bool {
        row.postponed?.isMovedHere ?? false
    }

    @ViewBuilder
    private func strengthLane(_ line: TrainerStrengthLine) -> some View {
        let model = app.trainer.strengthDayCard(line, day: Day(iso: iso) ?? app.trainer.currentDay)
        let lane = DSLane(title: TrainerDayScreenText.strength(model.title), detail: model.subtitle, showsChevron: line.source == .trainer) {
            HStack(spacing: DSSpacing.s2) {
                if model.isDone { Text(TrainerDayScreenText.doneMark).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text) }
                DSChip(text: TrainerDayScreenText.source(model))
            }
        }
        if line.source == .trainer {
            NavigationLink { TrainerStrengthWorkoutView(iso: iso, sessionId: line.id) } label: { lane }
                .buttonStyle(.cardLink)
        } else {
            lane
        }
    }

    private func context(_ row: TrainerDayRow, workout: TrainerWorkout) -> Text? {
        var parts: [String] = []
        if !isInWeekSplit, let index = app.trainer.weekNumber(of: workout.day) { parts.append(TrainerDayScreenText.week(index)) }
        if let plan = app.trainer.plan, plan.longMode == .blocks, workout.kind == .long, workout.day >= app.trainer.currentDay {
            parts.append(TrainerText.longStageCaption(stage: plan.longStage))
        }
        let edited = workout.edited && workout.kind != .off ? (isMoved(row) ? TrainerText.postponedTag : TrainerText.editedStatus) : nil
        return TrainerDayScreenText.context(parts, edited: edited)
    }

    @ViewBuilder
    private func workoutLink<Label: View>(_ activityId: Int64, sameDay: Bool, @ViewBuilder label: () -> Label) -> some View {
        if let onShowDone, sameDay {
            Button { onShowDone(activityId) } label: { label() }
                .buttonStyle(.cardLink)
        } else {
            NavigationLink { WorkoutDetailView(activityId: activityId).environment(\.isInWeekSplit, false) } label: { label() }
                .buttonStyle(.cardLink)
        }
    }
}
