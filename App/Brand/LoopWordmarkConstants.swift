import CoreGraphics

enum LoopWordmarkConstants {
    static let name = "loop"
    static let lead = "l"
    static let trail = "op"
    static let tabSize: CGFloat = 26
    static let trackHeightRatio: CGFloat = 0.54
    static let trackSpacingRatio: CGFloat = 0.02
    static let glyphOrigin = CGPoint(x: 12, y: 23)
    static let glyphSize = CGSize(width: 76, height: 54)
    static let outer = CGRect(x: 17, y: 28, width: 66, height: 44)
    static let inner = CGRect(x: 28.5, y: 39.5, width: 43, height: 21)
    static let outerLineWidth: CGFloat = 10
    static let innerLineWidth: CGFloat = 2.5
}
