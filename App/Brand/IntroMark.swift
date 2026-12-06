import SwiftUI

struct IntroMark: View {
    var body: some View {
        let geometry = IntroGeometry(size: CGSize(width: IntroConstants.markWidth, height: IntroConstants.markHeight))
        Canvas { context, _ in
            IntroTrack.drawRest(in: &context, geometry: geometry)
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .accessibilityHidden(true)
    }
}
