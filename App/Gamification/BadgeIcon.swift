import Insights
import SwiftUI

struct BadgeIcon: View {
    let kind: PlanBadgeKind
    let earned: Bool

    private typealias C = GamificationConstants

    var body: some View {
        ZStack {
            if earned {
                DSTrackOvalShape(inset: C.badgeLine / 2).stroke(BrandColors.text, lineWidth: C.badgeLine)
                Text(C.earnedMark).font(.system(size: C.badgeSymbolSize, weight: .bold)).foregroundStyle(BrandColors.text)
            } else {
                DSTrackOvalShape(inset: C.badgeLine / 2)
                    .stroke(BrandColors.dim, style: StrokeStyle(lineWidth: DSTrackOvalConstants.waitingLine, dash: DSTrackOvalConstants.waitingDash))
                Image(systemName: C.badgeSymbols[kind] ?? C.fallbackSymbol)
                    .font(.system(size: C.badgeSymbolSize, weight: .semibold))
                    .foregroundStyle(BrandColors.dim)
            }
        }
        .frame(width: C.badgeIconSize, height: C.badgeIconSize * DSTrackOvalConstants.heightRatio)
        .accessibilityHidden(true)
    }
}
