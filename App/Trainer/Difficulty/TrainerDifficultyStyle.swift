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
}
