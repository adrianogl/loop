import SwiftUI

struct TodayZoomSource: ViewModifier {
    let namespace: Namespace.ID?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: TodayConstants.workoutZoomID, in: namespace)
        } else {
            content
        }
    }
}
