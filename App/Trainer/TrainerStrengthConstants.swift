import Foundation
import Insights

enum TrainerStrengthConstants {
    static let prefsKey = "trainerStrengthPrefs"
    static let standaloneKey = "trainerStrengthStandalone"
    static let completedSets = 3
    static let painReviewDays = 7
    static let minuteOptions = [15, 20, 25, 30, 45, 60]
    static let focusOrder: [TrainerStrengthGroup] = [.upper, .lower, .fullBody, .core, .mobility]
    static let focusRows: [[TrainerStrengthGroup]] = [[.upper, .lower, .fullBody], [.core, .mobility]]
    static let chipRadius: CGFloat = 12
    static let sourceOrder: [TrainerStrengthSource] = [.mfit, .trainer]
    static let intensityOrder: [TrainerStrengthIntensity] = [.light, .moderate, .heavy]
    static let placeOrder: [StrengthPlace] = [.gym, .home, .bodyweight]
    static let regionOrder: [BodyRegion] = [.knee, .calfAchilles, .lowerBack, .hip, .shoulder]
    static let suggestionSymbol = "sparkles"
    static let menuSymbol = "ellipsis"
    static let weekRowHeight: CGFloat = 44
    static let rowSpacing: CGFloat = 10
    static let workoutTitle = "Força"
    static let moreSymbol = "ellipsis"
    static let bigNumberSize: CGFloat = 64
    static let indexWidth: CGFloat = 26
    static let swapMark = "↻"
    static let exercisesTitle = "Exercícios"
    static let bannerCorner = DSRadius.card
    static let bannerPadding = BrandConstants.cardPadding
    static let bannerBorder: CGFloat = 1.5
    static let bannerTint = 0.10
    static let dayChipCorner: CGFloat = 10
    static let weekdayLetters = ["S", "T", "Q", "Q", "S", "S", "D"]
    static let dayButtonSize: CGFloat = 44
    static let dayButtonSpacing: CGFloat = 6
    static let dayBlockedOpacity = 0.35
}
