import SwiftUI

enum DSResultTone: Equatable {
    case good, attention, bad

    var mark: String {
        switch self {
        case .good: DSResultLineConstants.goodMark
        case .attention: DSResultLineConstants.attentionMark
        case .bad: DSResultLineConstants.badMark
        }
    }

    var color: Color {
        switch self {
        case .good: BrandColors.accent
        case .attention: BrandColors.attentionText
        case .bad: BrandColors.danger
        }
    }

    var spokenName: String {
        switch self {
        case .good: DSResultLineConstants.goodSpoken
        case .attention: DSResultLineConstants.attentionSpoken
        case .bad: DSResultLineConstants.badSpoken
        }
    }
}
