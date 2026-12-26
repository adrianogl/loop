import SwiftUI

struct TrainerHeaderActions: Equatable {
    let id: AnyHashable?
    let view: AnyView

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}
