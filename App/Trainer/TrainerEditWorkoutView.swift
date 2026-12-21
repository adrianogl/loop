import Insights
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerEditWorkoutView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let iso: String
    var initialSwap: Day?
    @State private var draft: TrainerWorkoutDraft?
    @State private var swapWith: Day?

    private var model: TrainerModel { app.trainer }

    private var workout: TrainerWorkout? { model.row(for: iso)?.workout }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    if let workout, let draft {
                        let edited = TrainerEngine.applying(draft, to: workout)
                        header(workout, edited: edited, draft: draft)
                        values(draft)
                        swapSection(workout)
                        if workout.edited {
                            Button(TrainerText.revertButton) { revert(workout) }
                                .buttonStyle(.ds(.text))
                        }
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, DSSpacing.s2)
                .padding(.bottom, DSSpacing.s6)
            }
            .background(BrandBackground())
            .navigationTitle(TrainerText.editWorkoutTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(TrainerText.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(TrainerText.save) { save() }.disabled(!hasChanges) }
            }
        }
        .task {
            if draft == nil, let workout { draft = TrainerEngine.draft(of: workout) }
            if swapWith == nil, let initialSwap, let workout, model.swapCandidates(for: workout.day).contains(initialSwap) { swapWith = initialSwap }
        }
    }

    private var hasChanges: Bool {
        guard let workout, let draft else { return false }
        return swapWith != nil || TrainerEngine.draft(of: workout) != draft
    }

    private func header(_ workout: TrainerWorkout, edited: TrainerWorkout, draft: TrainerWorkoutDraft) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(TrainerText.distance(edited.totalMeters))
                .font(BrandFonts.number(TrainerConstants.editTotalSize))
                .foregroundStyle(BrandColors.text)
                .contentTransition(.numericText())
            Text(TrainerText.editCaption(workout, warmup: draft.isQuality ? warmupMeters(edited) : nil))
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
        }
        .accessibilityElement(children: .combine)
    }

    private func values(_ draft: TrainerWorkoutDraft) -> some View {
        DSLaneGroup(title: draft.isQuality ? TrainerText.seriesTitle : TrainerText.workoutEditTitle, first: true) {
            if draft.isQuality {
                DSStepperLane(
                    title: TrainerText.repeatsLabel, value: "\(draft.repeats)",
                    canDecrement: draft.repeats > TrainerEngine.editRepeatsRange.lowerBound,
                    canIncrement: draft.repeats < TrainerEngine.editRepeatsRange.upperBound,
                    onDecrement: { self.draft?.repeats -= 1 }, onIncrement: { self.draft?.repeats += 1 }
                )
                DSStepperLane(
                    title: TrainerText.blockLabel, value: TrainerText.distance(draft.blockMeters),
                    onDecrement: { self.draft?.blockMeters = TrainerEngine.nextBlockMeters(draft.blockMeters, up: false) },
                    onIncrement: { self.draft?.blockMeters = TrainerEngine.nextBlockMeters(draft.blockMeters, up: true) }
                )
                DSStepperLane(
                    title: TrainerText.restLabel, value: WorkoutFormat.clock(draft.restSeconds),
                    canDecrement: draft.restSeconds - TrainerEngine.editRestStepSeconds >= TrainerEngine.editRestRange.lowerBound,
                    canIncrement: draft.restSeconds + TrainerEngine.editRestStepSeconds <= TrainerEngine.editRestRange.upperBound,
                    onDecrement: { self.draft?.restSeconds -= TrainerEngine.editRestStepSeconds },
                    onIncrement: { self.draft?.restSeconds += TrainerEngine.editRestStepSeconds }
                )
                paceLane(draft, value: qualityPace(draft.pace))
            } else {
                DSStepperLane(
                    title: TrainerText.totalDistanceLabel, value: TrainerText.distance(draft.totalMeters),
                    canDecrement: draft.totalMeters - TrainerEngine.editDistanceStepMeters >= TrainerEngine.editDistanceRange.lowerBound,
                    canIncrement: draft.totalMeters + TrainerEngine.editDistanceStepMeters <= TrainerEngine.editDistanceRange.upperBound,
                    onDecrement: { self.draft?.totalMeters -= TrainerEngine.editDistanceStepMeters },
                    onIncrement: { self.draft?.totalMeters += TrainerEngine.editDistanceStepMeters }
                )
                paceLane(draft, value: TrainerText.pace(draft.pace))
            }
        }
    }

    private func paceLane(_ draft: TrainerWorkoutDraft, value: String) -> some View {
        DSStepperLane(
            title: TrainerText.paceLabel, value: value,
            canDecrement: draft.pace - TrainerEngine.editPaceStepSeconds >= TrainerEngine.editPaceRange.lowerBound,
            canIncrement: draft.pace + TrainerEngine.editPaceStepSeconds <= TrainerEngine.editPaceRange.upperBound,
            onDecrement: { self.draft?.pace -= TrainerEngine.editPaceStepSeconds },
            onIncrement: { self.draft?.pace += TrainerEngine.editPaceStepSeconds }
        )
    }

    private func swapSection(_ workout: TrainerWorkout) -> some View {
        let days = model.swapCandidates(for: workout.day)
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(TrainerText.swapTitle)
            if days.isEmpty {
                Text(TrainerText.swapEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            } else {
                DSFlowLayout(spacing: DSSpacing.s2) {
                    ForEach(days, id: \.iso) { day in
                        let chosen = swapWith == day
                        DSFilterChip(title: TrainerText.swapChip(day, workout: model.row(for: day.iso)?.workout), isSelected: chosen) {
                            swapWith = chosen ? nil : day
                        }
                    }
                }
                if let swapWith, let plan = model.plan,
                   let warning = TrainerEngine.swapWarning(plan: plan, day: workout.day, other: swapWith, candidates: days) {
                    (Text(TrainerText.warningLine(warning.title)).fontWeight(.semibold) + Text(" " + warning.text))
                        .font(.footnote)
                        .foregroundStyle(BrandColors.attentionText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func qualityPace(_ pace: Double) -> String {
        TrainerText.paceRange(low: pace - TrainerEngine.editPaceBand, high: pace + TrainerEngine.editPaceBand) ?? TrainerText.pace(pace)
    }

    private func warmupMeters(_ workout: TrainerWorkout) -> Double? {
        workout.steps.first { $0.kind == .warmup }?.meters
    }

    private func save() {
        guard let workout, let draft else { return }
        let edited = TrainerEngine.applying(draft, to: workout)
        let changed = TrainerEngine.draft(of: workout) != draft
        model.saveWorkoutEdit(day: workout.day, edited: changed ? edited : nil, swapWith: swapWith)
        dismiss()
    }

    private func revert(_ workout: TrainerWorkout) {
        Task {
            await model.revertWorkout(workout.day)
            dismiss()
        }
    }
}
