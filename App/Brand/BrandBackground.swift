import SwiftUI

struct BrandBackground: View {
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            BrandColors.background
            if sizeClass != .regular {
                RadialGradient(
                    colors: [BrandColors.accentGlow, .clear],
                    center: UnitPoint(x: 0.2, y: 0.05),
                    startRadius: 0,
                    endRadius: BrandConstants.glowRadius
                )
            }
        }
        .ignoresSafeArea()
    }
}
