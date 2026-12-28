import GarminAPI
import Insights
import LoopCore
import SwiftUI

struct StrengthWorkoutView: View {
    let model: StrengthModel
    let workoutId: Int64
    var dayIso: String?
    @State private var detail: ExerciseDetailInput?
    @State private var revision = 0

    var body: some View {
        let workout = workout
        StrengthPageScroll { isWide in
            if let workout {
                StrengthPlannedPage(
                    content: StrengthPageBuilder.planned(mfit: workout, bodyweightKeys: StrengthLiveStore().bodyweightKeys()), isWide: isWide,
                    onOpen: { detail = $0.detail }
                )
                .id(revision)
            }
        }
        .navigationTitle(workout.flatMap { Day(iso: $0.day) }.map(StrengthText.dayTitle) ?? StrengthText.workoutTitle)
        .navigationBarTitleDisplayMode(.inline)
        .dsModal(item: $detail, onDismiss: { revision += 1 }) { input in ExerciseDetailSheet(input: input) }
    }

    private var workout: StrengthWorkout? {
        guard var workout = model.workout(id: workoutId) else { return nil }
        if let dayIso { workout.day = dayIso }
        return workout
    }
}

struct StrengthSessionView: View {
    let model: StrengthModel
    let sets: StrengthSetsModel
    let sessionId: Int64
    @State private var detail: ExerciseDetailInput?
    @State private var correcting: StrengthCorrection?
    @State private var revision = 0

    private var live: StrengthLiveSnapshot? {
        StrengthLiveModel.shared.finished.flatMap { $0.finish?.activityId == sessionId ? $0 : nil }
    }

    var body: some View {
        let session = model.session(id: sessionId)
        StrengthPageScroll { isWide in
            if let session {
                StrengthDonePage(
                    content: StrengthDoneBuilder.content(input(session)), isWide: isWide, onOpen: { detail = $0.detail },
                    onCorrect: live == nil ? nil : { row, index in correcting = correction(row.id, index: index) }
                )
                .id(revision)
            }
        }
        .navigationTitle(session.map { StrengthText.dayTitle($0.day) } ?? StrengthText.sessionTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: live?.session.events.count) { sets.showStored(activityId: sessionId, live: live) }
        .dsModal(item: $detail, onDismiss: { revision += 1 }) { input in ExerciseDetailSheet(input: input) }
        .dsModal(item: $correcting) { item in
            StrengthLiveCorrectSheet(exercise: item.exercise, sets: item.sets, initialIndex: item.index) { index, reps, weight in
                correcting = nil
                StrengthLiveModel.shared.correct(exerciseId: item.id, setIndex: index, reps: reps, weight: weight)
            }
            .dsModalDetents([.height(StrengthLiveViewConstants.correctSheetHeight)])
        }
    }

    private func input(_ session: StrengthSession) -> StrengthDoneInput {
        let workout = session.workoutId.flatMap(model.workout)
        return StrengthDoneInput(
            session: session, workout: workout, state: sets.state, bodyweightKeys: StrengthLiveStore().bodyweightKeys(),
            previousBest: model.previousBest(sets.state.record?.plan, before: session.day), showsNext: model.isLatest(session)
        )
    }

    private func correction(_ exerciseId: String, index: Int) -> StrengthCorrection? {
        guard let live, let exercise = live.session.plan.exercise(exerciseId), let done = live.session.done[exerciseId], !done.isEmpty else { return nil }
        return StrengthCorrection(exercise: exercise, sets: done, index: index)
    }
}

struct StrengthVolumeView: View {
    let model: StrengthModel

    private typealias T = StrengthText
    private typealias C = StrengthConstants

    var body: some View {
        let rows = model.volumeRows
        let weeks = Array(model.volumeWeekStarts.dropLast())
        let last = rows.map { row in (row.group, Int(row.weekly.dropLast().last ?? 0), Int(row.weekly.dropLast().dropLast().last ?? 0)) }
            .sorted { $0.1 > $1.1 }
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.volumeTotalCaption).font(.caption).foregroundStyle(BrandColors.dim)
                    Text("\(last.reduce(0) { $0 + $1.1 })").font(BrandFonts.number(C.bigNumberSize)).foregroundStyle(BrandColors.text)
                }
                .accessibilityElement(children: .combine)
                if let top = last.first, let bottom = last.last, last.count > 1 {
                    DSAnswerHeadline(primary: T.volumeTop(T.groupName(top.0), top.1), secondary: T.volumeBottom(T.groupName(bottom.0), bottom.1))
                }
                grid(rows, weeks: weeks)
                DSLaneGroup(title: T.volumeLastWeekTitle) {
                    ForEach(last, id: \.0) { group, value, previous in
                        DSLane(title: T.groupName(group)) {
                            HStack(spacing: DSSpacing.s2) {
                                Text("\(value)").font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
                                Text(T.trendMark(value, previous))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(value > previous ? BrandColors.accent : value < previous ? BrandColors.attentionText : BrandColors.dim)
                                    .frame(width: C.trendWidth)
                            }
                        }
                    }
                }
                HStack(spacing: DSSpacing.s3) {
                    ForEach(Array(T.volumeLegend.enumerated()), id: \.offset) { index, label in
                        DSLegendItem(text: label, color: C.heat[index], mark: .square)
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(T.volumeTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func grid(_ rows: [StrengthVolumeRow], weeks: [Day]) -> some View {
        Grid(horizontalSpacing: C.cellSpacing, verticalSpacing: C.cellSpacing) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(Array(weeks.enumerated()), id: \.offset) { index, start in
                    Text(index == weeks.count - 1 ? T.volumeLastWeek : start.dayMonth)
                        .font(.caption2.weight(index == weeks.count - 1 ? .bold : .regular))
                        .foregroundStyle(index == weeks.count - 1 ? BrandColors.text : BrandColors.dim)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            ForEach(rows) { row in
                GridRow {
                    Text(T.groupName(row.group)).font(.footnote).foregroundStyle(BrandColors.text).lineLimit(1)
                        .gridColumnAlignment(.leading)
                    ForEach(Array(row.weekly.dropLast().enumerated()), id: \.offset) { _, value in
                        let level = StrengthMuscles.level(value, scale: .week)
                        Text("\(Int(value))")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(level > 0 ? C.heatText[level - 1] : BrandColors.text)
                            .frame(maxWidth: .infinity, minHeight: C.cellHeight)
                            .background(level > 0 ? C.heat[level - 1] : C.muscleOff, in: RoundedRectangle(cornerRadius: C.cellRadius, style: .continuous))
                    }
                }
            }
        }
    }
}
