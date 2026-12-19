import Insights
import SwiftUI

enum TrainerDifficultyStyle {
    static func fill(_ score: Int) -> Color {
        switch TrainerDifficulty.band(score) {
        case .light: BrandColors.zone(2)
        case .moderate: BrandColors.difficultyModerate
        case .hard: BrandColors.difficultyHard
        case .veryHard: BrandColors.danger
        }
    }

    static func text(_ score: Int) -> Color {
        switch TrainerDifficulty.band(score) {
        case .light: BrandColors.zoneText(2)
        case .moderate: BrandColors.difficultyModerateText
        case .hard: BrandColors.difficultyHardText
        case .veryHard: BrandColors.zoneText(5)
        }
    }

    static let legend: [(band: TrainerDifficultyBand, score: Int)] = [(.light, 1), (.moderate, 4), (.hard, 7), (.veryHard, 9)]
}
