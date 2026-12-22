import CoreGraphics
import OSLog

enum ProfileConstants {
    static let photoSide: CGFloat = 512
    static let jpegQualities: [CGFloat] = [0.8, 0.6, 0.4]
    static let maxUploadBytes = 300 * 1024
    static let fileName = "profile-photo.jpg"
    static let pendingKey = "profilePhoto.pending"
    static let largeSize: CGFloat = 72
    static let mediumSize: CGFloat = 52
    static let smallSize: CGFloat = 34
    static let tabSize: CGFloat = 24
    static let tabDot: CGFloat = 8
    static let dotRatio: CGFloat = 0.27
    static let dotBorder: CGFloat = 1.5
    static let dotInsetRatio: CGFloat = 0.02
    static let nameFont: CGFloat = 24
    static let initialsRatio: CGFloat = 0.36
    static let nameScale = 0.7
    static let cameraSymbol = "camera"
    static let cameraSymbolSize: CGFloat = 11
    static let cameraSize: CGFloat = 26
    static let cameraBorder: CGFloat = 3
    static let cameraOffset: CGFloat = 4
    static let headerTop: CGFloat = 4
    static let sheetRowHeight: CGFloat = 52
    static let sheetTop: CGFloat = 28
    static let sheetBottom: CGFloat = 16
    static let logger = Logger(subsystem: "loop", category: "ProfilePhoto")
}
