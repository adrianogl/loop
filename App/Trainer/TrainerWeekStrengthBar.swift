import SwiftUI

struct TrainerWeekStrengthBar: View {
    let exercises: [TrainerWeekStrengthExercise]
    let isPlanned: Bool
    @Environment(\.colorScheme) private var scheme

    private typealias C = TrainerWeekBoardConstants

    var body: some View {
        HStack(spacing: C.loadSegmentSpacing) {
            ForEach(exercises.indices, id: \.self) { index in
                Capsule().fill(color(exercises[index])).frame(height: C.loadHeight)
            }
        }
        .accessibilityHidden(true)
    }

    private func color(_ exercise: TrainerWeekStrengthExercise) -> Color {
        switch exercise {
        case .single: BrandColors.strength.opacity(isPlanned ? C.loadPlannedOpacity : 1)
        case .sequence: BrandColors.strengthSoft.opacity(isPlanned ? sequencePlannedOpacity : 1)
        }
    }

    private var sequencePlannedOpacity: Double {
        scheme == .dark ? TrainerWeekStrengthSetsConstants.sequencePlannedOpacityDark : TrainerWeekStrengthSetsConstants.sequencePlannedOpacityLight
    }
}
