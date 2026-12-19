import Insights
import SwiftUI

enum TrainerDifficultyStyle {
    static func fill(_ intensity: TrainerIntensity) -> Color {
        switch intensity {
        case .light: BrandColors.zone(2)
        case .moderate: BrandColors.difficultyModerate
        case .hard: BrandColors.difficultyHard
        }
    }

    static func text(_ intensity: TrainerIntensity) -> Color {
        switch intensity {
        case .light: BrandColors.zoneText(2)
        case .moderate: BrandColors.difficultyModerateText
        case .hard: BrandColors.difficultyHardText
        }
    }
}
