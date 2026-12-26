import Insights
import SwiftUI
import LoopCore

struct TrainerStrengthWorkoutView: View {
    @Environment(AppModel.self) private var app
    let iso: String
    let sessionId: UUID
    @State private var revision = 0
    @State private var swapping: GeneratedExercise?
    @State private var showsPain = false
    @State private var detail: ExerciseDetailInput?

    private var day: Day? { Day(iso: iso) }

    private var dayLabel: String {
        guard let day else { return TrainerStrengthConstants.workoutTitle }
        return TrainerStrengthText.dayTitle(day)
    }

    var body: some View {
        StrengthPageScroll { isWide in
            if let day, let workout = app.trainer.strengthWorkout(sessionId: sessionId, day: day) {
                content(workout, day: day, isWide: isWide).id(revision)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(dayLabel)
        .toolbar {
            if let day, app.trainer.claudeWorkout(on: day) != nil {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(ClaudeText.backToGenerator) {
                            app.trainer.claudeStore.remove(day)
                            revision += 1
                        }
                    } label: {
                        Image(systemName: TrainerStrengthConstants.moreSymbol)
                    }
                    .accessibilityLabel(TrainerStrengthText.moreLabel)
                }
            }
        }
        .dsModal(item: $swapping) { exercise in
            if let day, let workout = app.trainer.strengthWorkout(sessionId: sessionId, day: day) {
                TrainerSwapSheet(exercise: exercise, alternatives: app.trainer.strengthAlternatives(exerciseId: exercise.exerciseId, in: workout, day: day)) { choice in
                    TrainerStrengthPrefsStore().swap(exercise.replacedId ?? exercise.exerciseId, to: choice.id, on: iso)
                    revision += 1
                }
            }
        }
        .dsModal(isPresented: $showsPain, onDismiss: { revision += 1 }) { TrainerPainSheet() }
        .dsModal(item: $detail, onDismiss: { revision += 1 }) { input in ExerciseDetailSheet(input: input) }
    }

    @ViewBuilder
    private func content(_ workout: GeneratedStrengthWorkout, day: Day, isWide: Bool) -> some View {
        let stored = app.trainer.claudeWorkout(on: day)
        let isFree = app.trainer.isFreeClaudeDay(day)
        let plan = app.trainer.strengthPlan.flatMap { $0.isActive(on: day) ? $0 : nil }
        let week = isFree ? nil : plan.map { String(format: StrengthPlanText.weekFormat, $0.week(on: day), $0.totalWeeks) }
        let content = StrengthPageBuilder.planned(
            trainer: workout, day: iso, week: week, isClaude: isFree, bodyweightKeys: StrengthLiveStore().bodyweightKeys()
        )
        StrengthPlannedPage(
            content: content, isWide: isWide, onOpen: { detail = $0.detail },
            onSwap: { row in swapping = workout.exercises.indices.contains(row.number - 1) ? workout.exercises[row.number - 1] : nil }
        ) {
            ForEach(workout.adjustments, id: \.self) { adjustment in
                TrainerStrengthBanner(adjustment: adjustment) {
                    TrainerStrengthPrefsStore().setKeptOriginal(true, on: iso)
                    revision += 1
                }
            }
            if let why = stored?.why {
                DSLaneGroup {
                    DSLane(title: why) { ClaudeSourceChip() }
                }
            } else if stored != nil {
                ClaudeSourceChip()
            }
            if workout.exercises.isEmpty {
                Text(TrainerStrengthText.restLabel).font(.subheadline).foregroundStyle(BrandColors.dim)
            }
        } actions: {
            Button(TrainerStrengthText.painAction) { showsPain = true }.buttonStyle(.ds(.secondary))
        }
    }
}

struct TrainerStrengthBanner: View {
    let adjustment: StrengthAdjustment
    let onKeep: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            (Text(TrainerStrengthText.warningMark + TrainerStrengthText.adjustmentTitle(adjustment) + ". ").fontWeight(.semibold)
                + Text(TrainerStrengthText.adjustmentBody(adjustment)))
                .font(.footnote)
                .foregroundStyle(BrandColors.attentionText)
                .fixedSize(horizontal: false, vertical: true)
            if TrainerStrengthText.canKeepOriginal(adjustment) {
                Button(TrainerStrengthText.keepOriginal, action: onKeep).buttonStyle(.ds(.text))
            }
        }
    }
}

struct TrainerSwapSheet: View {
    @Environment(\.dismiss) private var dismiss
    let exercise: GeneratedExercise
    let alternatives: [CatalogExercise]
    let onPick: (CatalogExercise) -> Void

    var body: some View {
        DSModalStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    if alternatives.isEmpty {
                        Text(TrainerStrengthText.swapNone).font(.subheadline).foregroundStyle(BrandColors.dim)
                    } else {
                        DSLaneGroup {
                            ForEach(alternatives) { option in
                                Button {
                                    onPick(option)
                                    dismiss()
                                } label: {
                                    DSLane(title: option.name) {
                                        Text(TrainerStrengthText.use).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
                                    }
                                }
                                .buttonStyle(.cardLink)
                            }
                        }
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, DSSpacing.s2)
            }
            .background(BrandBackground())
            .navigationTitle(String(format: TrainerStrengthText.swapTitleFormat, exercise.name))
            .navigationBarTitleDisplayMode(.inline)
            .dsModalCancel(TrainerStrengthText.cancel)
        }
        .dsModalDetents([.medium])
    }
}

struct TrainerPainSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected = TrainerStrengthPrefsStore().load().pain

    var body: some View {
        DSModalStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    Text(TrainerStrengthText.painHint).font(.subheadline).foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    DSLaneGroup {
                        ForEach(TrainerStrengthConstants.regionOrder, id: \.self) { region in
                            let on = selected.contains(region)
                            Button {
                                if on { selected.remove(region) } else { selected.insert(region) }
                            } label: {
                                DSLane(title: TrainerStrengthText.regionName(region)) {
                                    Text(on ? TrainerStrengthText.markedLabel : TrainerStrengthText.unmarkedMark)
                                        .font(.subheadline.weight(on ? .bold : .regular))
                                        .foregroundStyle(on ? BrandColors.text : BrandColors.dim)
                                }
                                .fontWeight(on ? .bold : .regular)
                            }
                            .buttonStyle(.cardLink)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Button(TrainerStrengthText.save) {
                        TrainerStrengthPrefsStore().setPain(selected)
                        dismiss()
                    }
                    .buttonStyle(.ds(.primary))
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, DSSpacing.s2)
            }
            .background(BrandBackground())
            .navigationTitle(TrainerStrengthText.painTitle)
            .navigationBarTitleDisplayMode(.inline)
            .dsModalCancel(TrainerStrengthText.cancel)
        }
        .dsModalDetents([.medium, .large])
    }
}
