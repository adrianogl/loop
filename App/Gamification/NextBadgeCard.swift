import Insights
import SwiftUI

struct NextBadgeCard: View {
    let badge: PlanBadge

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            Text(T.nextBadgeTitle).font(.footnote).foregroundStyle(BrandColors.dim)
            HStack(spacing: DSSpacing.s4) {
                BadgeIcon(badge: badge, width: C.badgeNextWidth)
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(badge.title).font(.headline).foregroundStyle(BrandColors.text)
                    Text(T.nextDetail(badge)).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard(fillsHeight: true)
        .accessibilityElement(children: .combine)
    }
}
