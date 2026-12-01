import CoreGraphics
import Foundation

enum BrandLogoConstants {
    static let directory = "BrandLogos"
    static let fileExtension = "png"
    static let cornerRatio: CGFloat = 0.27
    static let symbolRatio: CGFloat = 0.5
    static let files: [BrandService: String] = [
        .garmin: "garmin",
        .mfit: "mfit",
        .strava: "strava",
        .claude: "claude",
    ]
}
