import SwiftUI

enum InstallConnection: Equatable, Sendable {
    case wifi, cellular, offline
}

enum InstallSource: Equatable, Sendable {
    case mac, invite
}

enum InstallExpiryStepMark: Equatable {
    case attention, done, neutral
    case number(Int)

    var symbol: String {
        switch self {
        case .attention: "!"
        case .done: "✓"
        case .neutral: "·"
        case .number(let value): String(value)
        }
    }

    var color: Color {
        switch self {
        case .attention: BrandColors.attentionText
        case .done: BrandColors.ready
        case .neutral, .number: BrandColors.dim
        }
    }
}

struct InstallExpiryStep: Equatable, Identifiable {
    let mark: InstallExpiryStepMark
    let title: String
    let detail: String

    var id: String { title }
}

struct InstallExpiryNotice: Equatable {
    let title: String
    let detail: String
    let isLastDay: Bool
}
