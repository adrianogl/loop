import SwiftUI

struct OverloadCard: View {
    let alert: OverloadAlert

    private typealias C = OverloadConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(String(format: TodayConstants.warningLineFormat, String(format: C.summaryFormat, alert.days)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.attentionText)
                .fixedSize(horizontal: false, vertical: true)
            DSLaneGroup {
                if let now = alert.restingNow, let base = alert.restingBase {
                    lane(C.resting, String(format: C.baseFormat, base), "\(now)", flagged: alert.restingHigh)
                }
                if let now = alert.hrvNow, let base = alert.hrvBase {
                    lane(C.hrv, String(format: C.baseHrvFormat, base), "\(now)", flagged: alert.hrvLow)
                }
                if let ratio = alert.ratio {
                    lane(C.load, C.loadRange, TodayText.decimal(ratio, fractionDigits: 1), flagged: alert.loadHigh)
                }
            }
            Text(C.advice).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func lane(_ label: String, _ base: String, _ value: String, flagged: Bool) -> some View {
        DSLane(title: label, detail: base, value: flagged ? C.flaggedPrefix + value : value, color: flagged ? BrandColors.danger : BrandColors.text)
    }
}
