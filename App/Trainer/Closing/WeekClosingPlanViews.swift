import LoopCore
import SwiftUI

struct WeekClosingCard: View {
    let start: Day
    let title: String
    let detail: String
    var status: WeekClosingStatus?

    var body: some View {
        TrainerRouteLink(route: .week(start.iso)) {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                HStack(spacing: DSSpacing.s3) {
                    VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                        Text(title).font(.headline).foregroundStyle(BrandColors.text)
                        Text(detail).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    CardLinkChevron()
                }
                if let status {
                    Rectangle().fill(BrandColors.line).frame(height: 1)
                    WeekClosingStatusLine(status: status)
                }
            }
            .brandCard()
            .accessibilityElement(children: .combine)
        }
    }
}

struct WeekClosingLane: View {
    let week: WeekClosingHeader

    var body: some View {
        TrainerRouteLink(route: .week(week.start.iso)) {
            DSLane(title: week.title, detail: week.detail, showsChevron: true)
        }
    }
}

struct WeekClosingStatusLine: View {
    let status: WeekClosingStatus

    var body: some View {
        if status.isPending {
            TrainerWarningLine(text: status.text)
        } else {
            Text(status.text).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
    }
}
