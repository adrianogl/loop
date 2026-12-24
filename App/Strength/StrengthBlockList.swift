import GarminAPI
import SwiftUI

struct StrengthBlockList: View {
    let blocks: [StrengthBlock]
    var workoutDay: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StrengthBlockRows(blocks: blocks, workoutDay: workoutDay)
        }
        .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}

struct StrengthBlockRows: View {
    let blocks: [StrengthBlock]
    var showsFirstDivider = true
    var workoutDay: String?
    @State private var detail: ExerciseDetailInput?
    @State private var revision = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                row(index + 1, block, divider: showsFirstDivider || index > 0)
            }
        }
        .id(revision)
        .dsModal(item: $detail, onDismiss: { revision += 1 }) { input in ExerciseDetailSheet(input: input) }
    }

    private func row(_ number: Int, _ block: StrengthBlock, divider: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
            Text("\(number)").font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.dim).frame(width: StrengthConstants.indexWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                ForEach(Array(block.exercises.enumerated()), id: \.offset) { _, exercise in
                    let input = ExerciseDetailInput.mfit(exercise, block: block, day: workoutDay)
                    Button { detail = input } label: {
                        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                            Text(exercise.name).font(.subheadline).foregroundStyle(BrandColors.text).multilineTextAlignment(.leading)
                            Spacer(minLength: DSSpacing.s2)
                            if block.note == nil || exercise.weight != nil {
                                Text(StrengthText.setsLabel(block.sets, detail: exercise.detail, weight: exercise.weight))
                                    .font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.text)
                                    .multilineTextAlignment(.trailing)
                            }
                            Image(systemName: StrengthConstants.openSymbol).font(.caption.weight(.semibold)).foregroundStyle(BrandColors.dim).accessibilityHidden(true)
                        }
                        .frame(minHeight: StrengthConstants.rowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(format: ExerciseDetailText.openFormat, exercise.name))
                }
                if let note = block.note {
                    Text(StrengthText.setsLabel(block.sets, detail: note, weight: nil)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                Text(StrengthText.restLabel(block.restSeconds)).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .padding(.vertical, DSSpacing.s2)
        .overlay(alignment: .top) { if divider { Rectangle().fill(BrandColors.line).frame(height: 1) } }
    }
}
