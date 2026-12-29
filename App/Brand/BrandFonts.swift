import SwiftUI

enum BrandFonts {
    static let largeTitle = Font.largeTitle.weight(.heavy).width(.expanded)
    static let cardTitle = Font.title2.weight(.heavy).width(.expanded)
    static let navigationLargeTitle = UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: .largeTitle).pointSize, weight: .heavy, width: .expanded)

    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.expanded)
    }

    static func symbol(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black)
    }

    static func number(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold).width(.condensed).monospacedDigit()
    }
}
