import CoreGraphics

struct IntroWordMetrics: Equatable {
    var leadWidth: CGFloat
    var trailWidth: CGFloat
    var textHeight: CGFloat
    var baseline: CGFloat
}

struct IntroWordLayout: Equatable {
    var leadOrigin: CGPoint
    var trailOrigin: CGPoint
    var lanes: WordmarkTrackLanes
    var frame: CGRect
}

struct IntroTrackLanes: Equatable {
    var outer: CGRect
    var inner: CGRect
    var outerLineWidth: CGFloat
    var innerLineWidth: CGFloat
    var runnerDiameter: CGFloat

    init(geometry: IntroGeometry) {
        outer = geometry.outer
        inner = geometry.inner
        outerLineWidth = TrackGlyphConstants.outerLineWidth * geometry.unit
        innerLineWidth = TrackGlyphConstants.innerLineWidth * geometry.unit
        runnerDiameter = TrackGlyphConstants.runner.width * geometry.unit
    }

    init(word: WordmarkTrackLanes) {
        outer = word.outer
        inner = word.inner
        outerLineWidth = word.outerLineWidth
        innerLineWidth = word.innerLineWidth
        runnerDiameter = word.runnerDiameter
    }

    init(oval: CGRect) {
        let line = oval.width * DSTrackOvalConstants.lineRatio
        let laneInset = oval.width * DSTrackOvalConstants.laneInsetRatio
        outer = oval.insetBy(dx: line / 2, dy: line / 2)
        inner = oval.insetBy(dx: laneInset, dy: laneInset)
        outerLineWidth = line
        innerLineWidth = DSTrackOvalConstants.laneLine
        runnerDiameter = line
    }

    static func interpolate(_ from: IntroTrackLanes, _ to: IntroTrackLanes, _ progress: Double) -> IntroTrackLanes {
        let amount = CGFloat(progress)
        var lanes = from
        lanes.outer = IntroGeometry.interpolate(from.outer, to.outer, progress)
        lanes.inner = IntroGeometry.interpolate(from.inner, to.inner, progress)
        lanes.outerLineWidth += (to.outerLineWidth - from.outerLineWidth) * amount
        lanes.innerLineWidth += (to.innerLineWidth - from.innerLineWidth) * amount
        lanes.runnerDiameter += (to.runnerDiameter - from.runnerDiameter) * amount
        return lanes
    }
}
