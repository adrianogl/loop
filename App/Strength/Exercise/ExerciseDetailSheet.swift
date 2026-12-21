import GarminAPI
import Insights
import SwiftUI
import UIKit

struct ExerciseDetailSheet: View {
    let input: ExerciseDetailInput
    @Environment(\.exerciseFeedbackStore) private var feedbackStore
    @Environment(\.exerciseNotesStore) private var notesStore

    init(input: ExerciseDetailInput) {
        self.input = input
    }

    @State private var model: ExerciseDetailModel?

    var body: some View {
        Group {
            if let model {
                ExerciseDetailScreen(model: model)
            }
        }
        .onAppear {
            guard model == nil, let feedbackStore, let notesStore else { return }
            model = ExerciseDetailModel(input: input, feedback: feedbackStore, notes: notesStore)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(BrandColors.background)
    }
}

struct ExerciseDetailScreen: View {
    @State private var model: ExerciseDetailModel
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    init(model: ExerciseDetailModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollViewReader { proxy in
            scroll
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)) { _ in
                    revealNotes(proxy)
                }
                .onChange(of: verticalSizeClass) {
                    revealNotes(proxy)
                }
        }
    }

    private func revealNotes(_ proxy: ScrollViewProxy) {
        guard model.draft != nil else { return }
        withAnimation { proxy.scrollTo(ExerciseDetailConstants.notesAnchor, anchor: .bottom) }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                ExerciseMediaCarousel(model: model)
                header
                ExerciseLoadBlock(input: model.input, perHand: model.isPerHand)
                steps
                ExerciseNotesSection(model: model).id(ExerciseDetailConstants.notesAnchor)
                ExerciseFeedbackSection(model: model)
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s6)
            .padding(.bottom, DSSpacing.s6)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectHidden(true, for: .top)
        .background(BrandColors.background)
    }

    private var header: some View {
        DSAnswerHeadline(primary: model.input.name, secondary: ExerciseDetailText.headerSentence(model.input), size: ExerciseDetailConstants.headlineSize)
    }

    @ViewBuilder
    private var steps: some View {
        let items = model.steps
        if !items.isEmpty {
            DSLaneGroup(title: ExerciseDetailText.stepsTitle) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                        Text("\(index + 1)").font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.dim)
                            .frame(width: ExerciseDetailConstants.indexWidth, alignment: .leading)
                        Text(step).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, DSLaneConstants.verticalPadding)
                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(ExerciseDetailText.stepsTitle + ". " + items.joined(separator: " "))
        }
    }
}

struct ExerciseLoadBlock: View {
    let input: ExerciseDetailInput
    let perHand: Bool

    var body: some View {
        if let suggestion = input.suggestedLoad {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(ExerciseDetailText.suggestedCaption(perHand: perHand)).font(.caption).foregroundStyle(BrandColors.dim)
                HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s2) {
                    Text("\(TrainerStrengthText.kilograms(suggestion.weight)) kg").font(BrandFonts.number(ExerciseDetailConstants.loadSize)).foregroundStyle(BrandColors.text)
                    if let change = ExerciseDetailText.loadChange(suggestion) {
                        Text(change).font(.subheadline.weight(.semibold))
                            .foregroundStyle(suggestion.weight > suggestion.baseWeight ? BrandColors.accent : BrandColors.attentionText)
                    }
                }
                Text(TrainerStrengthText.baseLine(suggestion)).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                if let calculation = ExerciseDetailText.calculation(suggestion, key: input.key) {
                    Text(calculation).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else if input.showsFirstTime {
            Text(TrainerStrengthText.firstTime)
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension ExerciseDetailInput {
    static func trainer(_ exercise: GeneratedExercise, day: String?) -> ExerciseDetailInput {
        let catalogExercise = StrengthCatalog.exercise(exercise.exerciseId)
        return ExerciseDetailInput(
            key: .catalog(exercise.exerciseId),
            name: exercise.name,
            dose: ExerciseDetailText.dose(exercise),
            load: exercise.weight.map { "\(TrainerStrengthText.kilograms($0)) kg" },
            suggestedLoad: exercise.suggestedLoad,
            pattern: catalogExercise?.pattern ?? StrengthCatalog.pattern(garminCategory: exercise.category),
            mfitNote: nil,
            workoutDay: day,
            rest: StrengthText.restLabel(Double(exercise.restSeconds)),
            showsFirstTime: exercise.weight == nil && catalogExercise?.takesLoad == true
        )
    }

    static func mfit(_ exercise: StrengthExercise, block: StrengthBlock, day: String?) -> ExerciseDetailInput {
        let key = ExerciseMediaCatalog.shared.key(forMFITName: exercise.name, category: exercise.category)
        let pattern: MovementPattern? = switch key {
        case .catalog(let id): StrengthCatalog.exercise(id)?.pattern ?? exercise.category.flatMap(StrengthCatalog.pattern(garminCategory:))
        case .mfit: exercise.category.flatMap(StrengthCatalog.pattern(garminCategory:))
        }
        return ExerciseDetailInput(
            key: key,
            name: exercise.name,
            dose: StrengthText.setsLabel(block.sets, detail: exercise.detail, weight: nil),
            load: exercise.weight.map(StrengthText.weightLabel),
            suggestedLoad: nil,
            pattern: pattern,
            mfitNote: block.note,
            workoutDay: day,
            rest: StrengthText.restLabel(block.restSeconds)
        )
    }
}
