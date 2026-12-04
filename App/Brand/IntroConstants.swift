import CoreGraphics

enum IntroConstants {
    static let markWidth: CGFloat = 280
    static let markHeight: CGFloat = 240
    static let trackSide: CGFloat = 160
    static let wordmarkCenterY: CGFloat = 186
    static let wordmarkSize: CGFloat = 30
    static let gaugeSize: CGFloat = 176
    static let gaugeLift: CGFloat = 32
    static let gaugeLineWidth = CGFloat(TodayConstants.gaugeLineWidth)
    static let chipOffset: CGFloat = 112
    static let chipPrefix = "Hoje: "
    static let chipHorizontalPadding: CGFloat = 16
    static let chipVerticalPadding: CGFloat = 10
    static let dimmedTrackOpacity = 0.22
    static let trackDimSeconds = 0.12
    static let fallbackLandingScale: CGFloat = 0.6
    static let holdSeconds = 0.15
    static let lapSeconds = 0.55
    static let morphSeconds = 0.4
    static let drainSeconds = 0.4
    static let readSeconds = 0.35
    static let flySeconds = 0.45
    static let revealSeconds = 0.3
    static let revealDelayWithoutGauge = 0.1
    static let finishFadeSeconds = 0.2
    static let reducedMotionSeconds = 0.5
    static let launchScale: CGFloat = 3
}
