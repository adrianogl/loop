import SwiftUI

enum BrandService: String, CaseIterable, Hashable {
    case garmin, strava, mfit, claude

    var systemImage: String {
        switch self {
        case .garmin: "triangle.fill"
        case .strava: "figure.run"
        case .mfit: "dumbbell.fill"
        case .claude: "sparkles"
        }
    }

    var tint: Color {
        switch self {
        case .garmin: Color(hex: 0x1F7AE0)
        case .mfit: Color(hex: 0xE5484D)
        case .strava: Color(hex: 0xFC4C02)
        case .claude: Color(hex: 0xD97757)
        }
    }
}
