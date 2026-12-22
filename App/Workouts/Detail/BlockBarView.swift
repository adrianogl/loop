import SwiftUI

struct BlockBarView: View {
    let bar: BlockBar?

    private typealias C = WorkoutDetailConstants

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(BrandColors.track).frame(height: C.barHeight)
                if let band = bar?.band {
                    BrandColors.accentFill.opacity(C.bandOpacity)
                        .frame(width: width * (band.upperBound - band.lowerBound), height: C.barHeight)
                        .clipShape(RoundedRectangle(cornerRadius: C.bandRadius, style: .continuous))
                        .offset(x: width * band.lowerBound)
                }
                if let flat = bar?.flat {
                    Capsule()
                        .strokeBorder(BrandColors.text, lineWidth: C.flatLineWidth)
                        .frame(width: C.flatMarkWidth)
                        .offset(x: (width - C.flatMarkWidth) * flat)
                }
                if let actual = bar?.actual {
                    Capsule()
                        .fill(BrandColors.text)
                        .frame(width: C.markWidth)
                        .offset(x: (width - C.markWidth) * actual)
                }
            }
        }
        .frame(height: C.markHeight)
        .accessibilityHidden(true)
    }
}
