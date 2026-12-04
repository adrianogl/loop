import Observation
import SwiftUI

@MainActor @Observable
final class IntroLanding {
    static let shared = IntroLanding()

    var gaugeFrame: CGRect?
}

extension View {
    func introLandingTarget() -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { IntroLanding.shared.gaugeFrame = $0 }
            .onDisappear { IntroLanding.shared.gaugeFrame = nil }
    }
}
