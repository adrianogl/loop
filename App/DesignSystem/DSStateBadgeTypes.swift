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

    func marked(_ text: String) -> String {
        mark.isEmpty ? text : mark + DSStateBadgeConstants.separator + text
    }

    var spokenName: String? {
        switch self {
        case .good: DSStateBadgeConstants.goodSpoken
        case .attention: DSStateBadgeConstants.attentionSpoken
        case .bad: DSStateBadgeConstants.badSpoken
        case .neutral: nil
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
