import Insights
import Storage
import SwiftUI
import LoopCore

struct TrainerDayView: View {
    @Environment(AppModel.self) private var app
    let iso: String
    var onShowDone: ((Int64) -> Void)? = nil
    @State private var adjust: TrainerAdjustEntry?
    @State private var choosingCourse = false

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
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(Day(iso: iso).map(TrainerText.longDate) ?? "")
        .sheet(item: $adjust) { TrainerAdjustView(entry: $0) }
        .sheet(isPresented: $choosingCourse) {
            if let day = Day(iso: iso), let row = app.trainer.visibleRow(for: iso) {
                CourseDayPickerSheet(day: day, resolvedId: app.trainer.resolvedCourse(for: row.workout)?.course.id)
            }
        }
    }

    @ViewBuilder
    private func content(_ row: TrainerDayRow) -> some View {
        let course = row.run == nil && row.hosted == nil ? app.trainer.resolvedCourse(for: row.workout) : nil
        let workout = CourseResolver.coursed(row.workout, course)
        let difficulty = app.trainer.difficulty(for: row)
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if workout.kind != .off {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                    Text(TrainerText.distance(workout.totalMeters))
                        .font(BrandFonts.number(TrainerDayScreenConstants.distanceSize))
                        .foregroundStyle(BrandColors.text)
                        .lineLimit(1)
                        .minimumScaleFactor(TrainerDayScreenConstants.scale)
                    if let estimate = app.trainer.timeEstimate(workout, run: row.run) {
                        Text(RunTimeText.range(estimate)).font(BrandFonts.number(TrainerDayScreenConstants.timeSize)).foregroundStyle(BrandColors.dim)
                    }
                    Spacer(minLength: 0)
                    Text(subtitle(workout)).font(.caption).foregroundStyle(BrandColors.dim).multilineTextAlignment(.trailing)
                }
            }
            DSAnswerHeadline(primary: TrainerDayScreenText.headline(workout), secondary: difficulty.map(TrainerDayScreenText.difficulty))
            if workout.edited && workout.kind != .off {
                Text(TrainerDayScreenText.warning(isMoved(row) ? TrainerText.postponedTag : TrainerText.editedStatus)).font(.footnote).foregroundStyle(BrandColors.attentionText)
            }
            if let note = TrainerText.otherDayNote(row.workout, run: row.run, hosted: row.hosted) {
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if let note = workout.note, !note.isEmpty {
                Text(TrainerText.notePrefix + TrainerDayScreenText.labelSeparator + note).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
        if !workout.steps.isEmpty {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSectionTitle(TrainerDayScreenText.stepsTitle)
                TrainerShapeChart(bars: course == nil ? TrainerText.shapeBars(workout.steps, in: workout) : CourseStructure.bars(workout.steps))
                TrainerStepList(
                    rows: course.map { CourseStructure.rows(workout, kind: $0.course.kind, bands: app.trainer.planZones.bands) } ?? TrainerText.stepRows(workout),
                    bands: app.trainer.planZones.bands
                )
                if workout.steps.contains(where: \.isStrides) {
                    Text(TodayConstants.stridesNote).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        if row.run == nil, let gel = app.trainer.gelPlan(workout, run: row.run) {
            DSSectionTitle(GelPlanText.sectionTitle(gel))
            GelSection(plan: gel)
        }
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(TrainerText.whyTitle)
            Text(workout.rationale).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            if let method = workout.method {
                Text(TrainerText.methodLine(method)).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if let course {
            CourseDayCard(resolved: course) { choosingCourse = true }
        }
        DSLaneGroup {
            if course == nil, row.run == nil, row.hosted == nil, CourseResolver.type(of: row.workout) != nil, !app.trainer.courseLibrary.courses.isEmpty {
                Button { choosingCourse = true } label: {
                    DSLane(title: CourseText.sectionTitle, value: CourseText.rowValueNone, style: .text, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
            ForEach(row.strength) { line in
                strengthLane(line)
            }
            if let run = row.run {
                workoutLink(run.activityId, sameDay: run.day == row.workout.day) {
                    DSLane(title: TrainerText.doneTitle, detail: TrainerDayScreenText.run(run), value: TrainerText.distance(run.meters), showsChevron: true)
                }
            }
        }
        if row.run == nil, let postpone = app.trainer.postponableLong(on: row.workout.day) {
            TrainerLongPostponeCard(postpone: postpone, longDay: app.trainer.plan?.dayPreference.longDay ?? postpone.from.isoWeekday, today: app.trainer.currentDay) {
                adjust = TrainerAdjustEntry(day: postpone.from, chip: .postponeLong)
            }
        } else if row.run == nil, app.trainer.movableWorkout(on: row.workout.day) != nil {
            TrainerMoveCard(day: row.workout.day, today: app.trainer.currentDay) {
                adjust = TrainerAdjustEntry(day: row.workout.day, chip: .postponeWorkout)
            } onReorder: {
                adjust = TrainerAdjustEntry(day: row.workout.day, chip: .reorderWeek)
            }
        }
        if app.trainer.canEdit(row) {
            Button { adjust = TrainerAdjustEntry(day: row.workout.day) } label: {
                Label(TrainerAdjustText.dayButton, systemImage: TrainerAdjustConstants.buttonSymbol)
            }
            .buttonStyle(.ds(.primary))
            .padding(.top, DSSpacing.s2)
        }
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

    private func subtitle(_ workout: TrainerWorkout) -> String {
        var parts: [String] = []
        if let index = app.trainer.weekIndex(of: workout.day) { parts.append(TrainerDayScreenText.week(index)) }
        if let plan = app.trainer.plan, plan.longMode == .blocks, workout.kind == .long, workout.day >= app.trainer.currentDay {
            parts.append(TrainerText.longStageCaption(stage: plan.longStage))
        }
        return parts.joined(separator: TrainerDayScreenText.labelSeparator)
    }

    @ViewBuilder
    private func workoutLink<Label: View>(_ activityId: Int64, sameDay: Bool, @ViewBuilder label: () -> Label) -> some View {
        if let onShowDone, sameDay {
            Button { onShowDone(activityId) } label: { label() }
                .buttonStyle(.cardLink)
        } else {
            NavigationLink { WorkoutDetailView(activityId: activityId) } label: { label() }
                .buttonStyle(.cardLink)
        }
    }
}
