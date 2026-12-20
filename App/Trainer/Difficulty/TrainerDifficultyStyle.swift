import Insights
import SwiftUI

enum TrainerDifficultyStyle {
    static func fill(_ intensity: TrainerIntensity) -> Color {
        switch intensity {
        case .light: BrandColors.intensityLight
        case .moderate: BrandColors.intensityModerate
        case .hard: BrandColors.intensityHard
        }
    }

    static func isStriped(_ intensity: TrainerIntensity) -> Bool {
        intensity == .hard
    }
}

struct TrainerIntensityFill<S: Shape>: View {
    let intensity: TrainerIntensity
    let shape: S

    var body: some View {
        if TrainerDifficultyStyle.isStriped(intensity) {
            shape.dsStriped(TrainerDifficultyStyle.fill(intensity), stripe: BrandColors.intensityStripe)
        } else {
            shape.fill(TrainerDifficultyStyle.fill(intensity))
        }
    }
}
