import SwiftUI

struct IntroMark: View {
    var body: some View {
        let geometry = IntroGeometry(size: CGSize(width: IntroConstants.markWidth, height: IntroConstants.markHeight))
        ZStack {
            Canvas { context, _ in
                IntroTrack.draw(in: &context, geometry: geometry, state: .rest)
            }
            Logo(showsTagline: false, showsIcon: false, fontSize: IntroConstants.wordmarkSize)
                .position(geometry.wordmarkCenter)
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .accessibilityHidden(true)
    }
}
