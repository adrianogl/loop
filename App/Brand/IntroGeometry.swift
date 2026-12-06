import CoreGraphics

struct IntroGeometry: Equatable {
    var size: CGSize

    private typealias C = IntroConstants
    private typealias W = LoopWordmarkConstants

    var unit: CGFloat { C.trackSide / TrackGlyphConstants.canvas }
    var markOrigin: CGPoint { CGPoint(x: (size.width - C.markWidth) / 2, y: (size.height - C.markHeight) / 2) }
    var outer: CGRect { place(TrackGlyphConstants.outer) }
    var inner: CGRect { place(TrackGlyphConstants.inner) }

    func word(_ metrics: IntroWordMetrics) -> IntroWordLayout {
        let height = C.wordmarkSize * W.trackHeightRatio
        let gap = C.wordmarkSize * W.trackSpacingRatio
        let probe = WordmarkTrackLanes(origin: .zero, height: height)
        let origin = CGPoint(x: outer.midX - probe.outer.midX, y: outer.midY - probe.outer.midY)
        let lanes = WordmarkTrackLanes(origin: origin, height: height)
        let baseline = origin.y + height
        let leadX = origin.x - gap - metrics.leadWidth
        let trailX = origin.x + lanes.glyphWidth + gap
        let top = baseline - metrics.baseline
        return IntroWordLayout(
            leadOrigin: CGPoint(x: leadX, y: top),
            trailOrigin: CGPoint(x: trailX, y: top),
            lanes: lanes,
            frame: CGRect(x: leadX, y: top, width: trailX + metrics.trailWidth - leadX, height: metrics.textHeight)
        )
    }

    static func flight(from word: CGRect, to target: CGRect, progress: Double) -> CGAffineTransform {
        guard word.width > 0 else { return .identity }
        let amount = CGFloat(progress)
        let scale = target.width / word.width
        let shift = CGPoint(x: target.minX - scale * word.minX, y: target.midY - scale * word.midY)
        let current = 1 + (scale - 1) * amount
        return CGAffineTransform(a: current, b: 0, c: 0, d: current, tx: shift.x * amount, ty: shift.y * amount)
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
