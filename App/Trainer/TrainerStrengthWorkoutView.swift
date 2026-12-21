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
        ScrollView {
            VStack(alignment: .leading, spacing: TrainerStrengthConstants.rowSpacing) {
                if let day, let workout = app.trainer.strengthWorkout(sessionId: sessionId, day: day) {
                    content(workout)
                }
            }
            .id(revision)
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(BrandBackground())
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
        .sheet(item: $swapping) { exercise in
            if let day, let workout = app.trainer.strengthWorkout(sessionId: sessionId, day: day) {
                TrainerSwapSheet(exercise: exercise, alternatives: app.trainer.strengthAlternatives(exerciseId: exercise.exerciseId, in: workout, day: day)) { choice in
                    TrainerStrengthPrefsStore().swap(exercise.replacedId ?? exercise.exerciseId, to: choice.id, on: iso)
                    revision += 1
                }
            }
        }
        .sheet(isPresented: $showsPain, onDismiss: { revision += 1 }) { TrainerPainSheet() }
        .sheet(item: $detail, onDismiss: { revision += 1 }) { input in ExerciseDetailSheet(input: input) }
    }

    @ViewBuilder
    private func content(_ workout: GeneratedStrengthWorkout) -> some View {
        let stored = day.flatMap { app.trainer.claudeWorkout(on: $0) }
        let isClaude = day.map(app.trainer.isFreeClaudeDay) == true || stored != nil
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(alignment: .lastTextBaseline) {
                Text(String(format: TrainerStrengthText.minutesFormat, Int(workout.estimatedMinutes.rounded())))
                    .font(BrandFonts.number(TrainerStrengthConstants.bigNumberSize))
                    .foregroundStyle(BrandColors.text)
                Spacer(minLength: DSSpacing.s2)
                if isClaude { ClaudeSourceChip() } else { TrainerStrengthSourceChip(source: .trainer) }
            }
            DSAnswerHeadline(primary: TrainerStrengthText.dayHeadline(workout), secondary: TrainerStrengthText.exercisesCount(workout.exercises.count))
        }
        ForEach(workout.adjustments, id: \.self) { adjustment in
            TrainerStrengthBanner(adjustment: adjustment) {
                TrainerStrengthPrefsStore().setKeptOriginal(true, on: iso)
                revision += 1
            }
        }
        if let why = stored?.why {
            DSLaneGroup {
                DSLane(title: why) {
                    DSChip(text: ClaudeText.settingsTitle)
                }
            }
        }
        if workout.exercises.isEmpty {
            Text(TrainerStrengthText.restLabel).font(.subheadline).foregroundStyle(BrandColors.dim)
        } else {
            DSLaneGroup(title: TrainerStrengthConstants.exercisesTitle) {
                ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                    TrainerExerciseRow(index: index + 1, exercise: exercise, onOpen: { detail = .trainer(exercise, day: iso) }, onSwap: { swapping = exercise })
                }
            }
        }
        Button(TrainerStrengthText.painButton) { showsPain = true }
            .buttonStyle(.ds(.text))
    }
}

struct TrainerExerciseRow: View {
    var index: Int?
    let exercise: GeneratedExercise
    let onOpen: () -> Void
    let onSwap: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            Button(action: onOpen) {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                    if let index {
                        Text("\(index)").font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.dim)
                            .frame(width: TrainerStrengthConstants.indexWidth, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                        Text(exercise.name).font(.subheadline).foregroundStyle(BrandColors.text).multilineTextAlignment(.leading)
                        Text(TrainerStrengthText.rowDetail(exercise)).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                    Spacer(minLength: DSSpacing.s2)
                    Text(TrainerStrengthText.rowDose(exercise)).font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.text)
                        .lineLimit(1).fixedSize()
                }
                .padding(.vertical, DSLaneConstants.verticalPadding)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(format: ExerciseDetailText.openFormat, exercise.name))
            Button(action: onSwap) {
                Text(TrainerStrengthConstants.swapMark).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.dim)
                    .frame(width: ExerciseDetailConstants.minTarget, height: ExerciseDetailConstants.minTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(format: TrainerStrengthText.swapTitleFormat, exercise.name))
        }
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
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
        NavigationStack {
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(TrainerStrengthText.cancel) { dismiss() } }
            }
        }
        .presentationDetents([.medium])
    }
}

struct TrainerPainSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected = TrainerStrengthPrefsStore().load().pain

    var body: some View {
        NavigationStack {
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(TrainerStrengthText.cancel) { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
