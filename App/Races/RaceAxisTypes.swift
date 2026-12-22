import SwiftUI

struct RaceAxisLabel: Equatable {
    let text: String
    let position: Double
}

enum RaceAxisPosition: LayoutValueKey {
    static let defaultValue = 0.0
}
