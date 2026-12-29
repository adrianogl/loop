import SwiftUI
import UIKit

enum MoreTabIcon {
    private typealias C = MoreHubConstants

    static func image(selected: Bool, attention: Bool, traits: UITraitCollection) -> UIImage {
        guard let symbol = UIImage(systemName: C.systemImage, withConfiguration: UIImage.SymbolConfiguration(pointSize: C.symbolSize, weight: .semibold)) else { return UIImage() }
        guard attention else { return symbol }
        let tint = UIColor(selected ? BrandColors.accent : BrandColors.text).resolvedColor(with: traits)
        let size = CGSize(width: C.tabSize, height: C.tabSize)
        return UIGraphicsImageRenderer(size: size).image { _ in
            symbol.withTintColor(tint, renderingMode: .alwaysOriginal)
                .draw(at: CGPoint(x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2))
            UIColor(BrandColors.attention).resolvedColor(with: traits).setFill()
            UIBezierPath(ovalIn: CGRect(x: size.width - C.tabDot, y: 0, width: C.tabDot, height: C.tabDot)).fill()
        }.withRenderingMode(.alwaysOriginal)
    }
}
