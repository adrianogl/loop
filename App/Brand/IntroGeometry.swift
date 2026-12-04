import CoreGraphics

struct IntroGeometry: Equatable {
    var size: CGSize

    private typealias C = IntroConstants

    var unit: CGFloat { C.trackSide / TrackGlyphConstants.canvas }
    var markOrigin: CGPoint { CGPoint(x: (size.width - C.markWidth) / 2, y: (size.height - C.markHeight) / 2) }
    var outer: CGRect { place(TrackGlyphConstants.outer) }
    var inner: CGRect { place(TrackGlyphConstants.inner) }
    var gaugeCenter: CGPoint { CGPoint(x: outer.midX, y: outer.midY - C.gaugeLift) }
    var gaugeRect: CGRect { CGRect.centered(at: gaugeCenter, side: C.gaugeSize) }
    var wordmarkCenter: CGPoint { CGPoint(x: size.width / 2, y: markOrigin.y + C.wordmarkCenterY) }
    var chipCenter: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2 + C.chipOffset) }

    func landingRect(_ landing: CGRect?) -> CGRect {
        landing ?? CGRect.centered(at: gaugeCenter, side: C.gaugeSize * C.fallbackLandingScale)
    }

    static func interpolate(_ from: CGRect, _ to: CGRect, _ progress: Double) -> CGRect {
        let amount = CGFloat(progress)
        return CGRect(
            x: from.minX + (to.minX - from.minX) * amount,
            y: from.minY + (to.minY - from.minY) * amount,
            width: from.width + (to.width - from.width) * amount,
            height: from.height + (to.height - from.height) * amount
        )
    }

    private var trackOrigin: CGPoint {
        CGPoint(x: markOrigin.x + (C.markWidth - C.trackSide) / 2, y: markOrigin.y)
    }

    private func place(_ rect: CGRect) -> CGRect {
        rect.scaled(by: unit).offsetBy(dx: trackOrigin.x, dy: trackOrigin.y)
    }
}
