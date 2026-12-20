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
            VStack(alignment: .leading, spacing: 10) {
                if let row = app.trainer.row(for: iso) {
                    content(row)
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
            if let day = Day(iso: iso), let row = app.trainer.row(for: iso) {
                CourseDayPickerSheet(day: day, resolvedId: app.trainer.resolvedCourse(for: row.workout)?.course.id)
            }
        }
    }

    @ViewBuilder
    private func content(_ row: TrainerDayRow) -> some View {
        let course = row.run == nil && row.hosted == nil ? app.trainer.resolvedCourse(for: row.workout) : nil
        let workout = CourseResolver.coursed(row.workout, course)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(workout.title).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
                if workout.edited && workout.kind != .off {
                    Text(isMoved(row) ? TrainerText.postponedTag : TrainerText.editedStatus).font(.caption.weight(.semibold)).foregroundStyle(BrandColors.attentionText)
                }
            }
            Text(subtitle(workout)).font(.caption).foregroundStyle(BrandColors.dim)
            if let note = TrainerText.otherDayNote(row.workout, run: row.run, hosted: row.hosted) {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim)
            }
            if workout.kind != .off {
                numbers(workout, estimate: app.trainer.timeEstimate(workout, run: row.run), course: course)
                    .padding(.top, 8)
            }
            if let difficulty = app.trainer.difficulty(for: row) {
                TrainerDifficultyBlock(difficulty: difficulty)
                    .padding(.top, DSSpacing.s2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        if let course {
            section(CourseText.sectionTitle)
            CourseDayCard(resolved: course) { choosingCourse = true }
        } else if row.run == nil, row.hosted == nil, CourseResolver.type(of: row.workout) != nil, !app.trainer.courseLibrary.courses.isEmpty {
            Button { choosingCourse = true } label: {
                TrainerPlanRow(title: CourseText.sectionTitle, value: CourseText.rowValueNone, showsChevron: true, showsDivider: false)
            }
            .buttonStyle(.plain)
            .brandCard()
        }
        if !workout.steps.isEmpty {
            section(TrainerText.structureTitle)
            VStack(alignment: .leading, spacing: 10) {
                TrainerShapeChart(bars: course == nil ? TrainerText.shapeBars(workout.steps) : CourseStructure.bars(workout.steps))
                TrainerStepList(
                    rows: course.map { CourseStructure.rows(workout, kind: $0.course.kind, bands: app.trainer.planZones.bands) } ?? TrainerText.stepRows(workout),
                    bands: app.trainer.planZones.bands
                )
                if workout.steps.contains(where: \.isStrides) {
                    Text(TodayConstants.stridesNote).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            .brandCard()
        }
        if row.run == nil, let gel = app.trainer.gelPlan(workout, run: row.run) {
            section(GelPlanText.sectionTitle(gel))
            GelSection(plan: gel).brandCard()
        }
        section(TrainerText.whyTitle)
        VStack(alignment: .leading, spacing: 8) {
            Text(workout.rationale).font(.footnote).foregroundStyle(BrandColors.text)
            if let method = workout.method {
                Text(TrainerText.methodLine(method)).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        if !row.strength.isEmpty {
            section(TrainerText.strengthDayTitle)
            ForEach(row.strength) { line in
                strengthCard(line)
            }
        }
        if let run = row.run {
            section(TrainerText.doneTitle)
            runCard(run, sameDay: run.day == row.workout.day)
        }
        if row.run == nil, let postpone = app.trainer.postponableLong(on: row.workout.day) {
            TrainerLongPostponeCard(postpone: postpone, longDay: app.trainer.plan?.dayPreference.longDay ?? postpone.from.isoWeekday, today: app.trainer.currentDay) {
                adjust = TrainerAdjustEntry(day: postpone.from, chip: .postponeLong)
            }
            .padding(.top, DSSpacing.s2)
        } else if row.run == nil, app.trainer.movableWorkout(on: row.workout.day) != nil {
            TrainerMoveCard(day: row.workout.day, today: app.trainer.currentDay) {
                adjust = TrainerAdjustEntry(day: row.workout.day, chip: .postponeWorkout)
            } onReorder: {
                adjust = TrainerAdjustEntry(day: row.workout.day, chip: .reorderWeek)
            }
            .padding(.top, DSSpacing.s2)
        }
        if app.trainer.canEdit(row) {
            Button { adjust = TrainerAdjustEntry(day: row.workout.day) } label: {
                TrainerPlanRow(title: TrainerAdjustText.dayButton, value: nil, showsChevron: true, showsDivider: false)
            }
            .buttonStyle(.plain)
            .brandCard()
            .padding(.top, DSSpacing.s2)
        }
    }

    private func isMoved(_ row: TrainerDayRow) -> Bool {
        row.postponed?.isMovedHere ?? false
    }

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop - TrainerConstants.detailSpacing)
            .padding(.bottom, DSSpacing.sectionBottom - TrainerConstants.detailSpacing)
    }

    @ViewBuilder
    private func strengthCard(_ line: TrainerStrengthLine) -> some View {
        let card = StrengthDayCard(model: app.trainer.strengthDayCard(line, day: Day(iso: iso) ?? app.trainer.currentDay))
        if line.source == .trainer {
            NavigationLink { TrainerStrengthWorkoutView(iso: iso, sessionId: line.id) } label: { card }
                .buttonStyle(.cardLink)
        } else {
            card
        }
    }

    private func subtitle(_ workout: TrainerWorkout) -> String {
        var parts = [TrainerText.distance(workout.totalMeters)]
        if let index = app.trainer.weekIndex(of: workout.day) { parts.append("semana \(index) do plano") }
        if let plan = app.trainer.plan, plan.longMode == .blocks, workout.kind == .long, workout.day >= app.trainer.currentDay {
            parts.append(TrainerText.longStageCaption(stage: plan.longStage))
        }
        return parts.joined(separator: " · ")
    }

    private func numbers(_ workout: TrainerWorkout, estimate: RunTimeRange?, course: ResolvedCourse?) -> some View {
        var items = [(TrainerText.distance(workout.totalMeters), TrainerText.plannedLabel)]
        if let range = TrainerText.paceRange(low: workout.paceLow, high: workout.paceHigh) {
            items.append((course == nil ? range : range.replacingOccurrences(of: CourseConstants.paceSuffix, with: ""), course == nil ? TrainerText.paceLabel : CourseText.paceInPlan))
        }
        if let estimate { items.append((RunTimeText.range(estimate), course.map { CourseText.timeOn($0.course) } ?? RunTimeConstants.label)) }
        if let note = workout.note, !note.isEmpty { items.append((note, TrainerText.notePrefix)) }
        return HStack(alignment: .top, spacing: 12) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.0).font(BrandFonts.number(17)).foregroundStyle(BrandColors.text).lineLimit(2).minimumScaleFactor(0.7)
                    Text(item.1).font(.caption2).foregroundStyle(BrandColors.dim)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func runCard(_ run: TrainerRun, sameDay: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            TrainerRunStats(run: run)
            workoutLink(run.activityId, sameDay: sameDay)
                .padding(.top, 4)
        }
        .brandCard()
    }

    @ViewBuilder
    private func workoutLink(_ activityId: Int64, sameDay: Bool) -> some View {
        if let onShowDone, sameDay {
            Button { onShowDone(activityId) } label: { CardLinkFooter(title: CardLinkConstants.workout) }
                .buttonStyle(.cardLink)
        } else {
            NavigationLink { WorkoutDetailView(activityId: activityId) } label: { CardLinkFooter(title: CardLinkConstants.workout) }
                .buttonStyle(.cardLink)
        }
    }
}
