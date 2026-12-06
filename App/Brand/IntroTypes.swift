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
