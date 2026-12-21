import Observation
import SwiftUI

@MainActor @Observable
final class IntroLanding {
    static let shared = IntroLanding()

    var wordmarkFrame: CGRect?
    var ovalFrame: CGRect?
}

extension View {
    func introLandingTarget() -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { IntroLanding.shared.wordmarkFrame = $0 }
            .onDisappear { IntroLanding.shared.wordmarkFrame = nil }
    }

    func introLandingOval() -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { IntroLanding.shared.ovalFrame = $0 }
            .onDisappear { IntroLanding.shared.ovalFrame = nil }
    }
}
