import SwiftUI

struct ScoreScaleView: View {
    let scale: ScoreScale

    private typealias C = ScoreDetailConstants

    var body: some View {
        VStack(spacing: DSSpacing.tight) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(BrandColors.track).frame(height: C.scaleHeight)
                    Rectangle().fill(BrandColors.dim).frame(width: C.scaleMarkWidth, height: C.scaleThumb)
                        .offset(x: width * C.usualPosition - C.scaleMarkWidth / 2)
                    Circle().fill(BrandColors.text).stroke(BrandColors.card, lineWidth: C.scaleThumbBorder).frame(width: C.scaleThumb, height: C.scaleThumb)
                        .offset(x: (width - C.scaleThumb) * min(max(scale.position, 0), 1))
                }
            }
            .frame(height: C.scaleThumb)
            HStack(alignment: .top, spacing: DSSpacing.s1) {
                ForEach(Array(scale.ends.enumerated()), id: \.offset) { index, end in
                    let isFirst = index == 0
                    let isLast = index == scale.ends.count - 1
                    VStack(alignment: isFirst ? .leading : isLast ? .trailing : .center, spacing: 0) {
                        Text(end.value).monospacedDigit()
                        Text(end.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: isFirst ? .leading : isLast ? .trailing : .center)
                }
            }
            .font(.footnote)
            .foregroundStyle(BrandColors.dim)
        }
        .accessibilityElement(children: .combine)
    }
}
