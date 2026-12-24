import SwiftUI

enum DSModalDepth {
    case none
    case root
    case step
}

enum DSModalStyle {
    case sheet
    case cover
}

extension EnvironmentValues {
    @Entry var dsModalDepth = DSModalDepth.none
    @Entry var dsCloseModal: @MainActor () -> Void = {}
}
