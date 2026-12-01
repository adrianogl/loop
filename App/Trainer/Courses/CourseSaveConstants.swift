import CoreGraphics
import Foundation
import UniformTypeIdentifiers

enum CourseSaveConstants {
    static let gpxExtension = ".gpx"
    static let gpxFilenameExtension = "gpx"
    static let detectionPoints = 1_000
    static let joinLengthShare = 0.1
    static let fieldHeight: CGFloat = 44
    static let approachLineWidth: CGFloat = 3
    static let approachDash: [CGFloat] = [2, 6]
    static let failedBorderOpacity = 0.35
}

extension UTType {
    static let gpx = UTType(filenameExtension: CourseSaveConstants.gpxFilenameExtension, conformingTo: .xml) ?? .xml
}
