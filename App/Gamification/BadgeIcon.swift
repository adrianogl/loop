import Insights
import SwiftUI

struct BadgeIcon: View {
    let badge: PlanBadge
    let width: CGFloat

    private typealias C = GamificationConstants

    var body: some View {
        ZStack {
            if badge.earned != nil {
                DSTrackOvalShape().fill(BrandColors.accentFill)
            } else {
                DSTrackOvalShape(inset: line / 2).stroke(BrandColors.iconTile, lineWidth: line)
                if share > 0 {
                    DSTrackOvalShape(inset: line / 2)
                        .trim(from: 0, to: share)
                        .stroke(BrandColors.accentFill, style: StrokeStyle(lineWidth: line, lineCap: .round))
                }
            }
            Image(systemName: C.badgeSymbols[badge.kind] ?? C.fallbackSymbol)
                .font(.system(size: width * C.badgeSymbolRatio, weight: .semibold))
                .foregroundStyle(symbolColor)
        }
        .frame(width: width, height: width * DSTrackOvalConstants.heightRatio)
        .accessibilityHidden(true)
    }

    private var line: CGFloat { width * DSTrackOvalConstants.lineRatio }

    private var share: Double { badge.isOpen ? badge.progress?.share ?? 0 : 0 }

    private var symbolColor: Color {
        if badge.earned != nil { return BrandColors.onAccent }
        return share > 0 ? BrandColors.text : BrandColors.dim
    }
}
