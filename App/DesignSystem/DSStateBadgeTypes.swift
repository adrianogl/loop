import SwiftUI

enum DSStateTone: Equatable {
    case good, attention, bad, neutral

    var mark: String {
        switch self {
        case .good: DSStateBadgeConstants.goodMark
        case .attention: DSStateBadgeConstants.attentionMark
        case .bad: DSStateBadgeConstants.badMark
        case .neutral: DSStateBadgeConstants.neutralMark
        }
    }

    var color: Color {
        switch self {
        case .good: BrandColors.accent
        case .attention: BrandColors.attentionText
        case .bad: BrandColors.danger
        case .neutral: BrandColors.dim
        }
    }
}
