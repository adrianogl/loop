import Insights
import SwiftUI

struct BadgeIcon: View {
    let kind: PlanBadgeKind
    let earned: Bool

    private typealias C = GamificationConstants

    var body: some View {
        let shape = Capsule()
        ZStack {
            shape.fill(earned ? BrandColors.accentFill.opacity(C.badgeFillOpacity) : Color.clear)
            shape.stroke(earned ? BrandColors.accent : BrandColors.track, lineWidth: C.badgeLine)
            Image(systemName: C.badgeSymbols[kind] ?? C.fallbackSymbol)
                .font(.system(size: C.badgeSymbolSize, weight: .bold))
                .foregroundStyle(earned ? BrandColors.accent : BrandColors.dim)
        }
        .padding(C.badgeLine / 2)
        .aspectRatio(1 / C.badgeAspect, contentMode: .fit)
        .frame(maxWidth: C.badgeIconSize)
        .accessibilityHidden(true)
    }
}
