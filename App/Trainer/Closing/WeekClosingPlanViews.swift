import LoopCore
import SwiftUI

struct WeekClosingCard: View {
    let start: Day
    let title: String
    let detail: String
    var status: WeekClosingStatus?

    var body: some View {
        NavigationLink(value: TrainerRoute.week(start.iso)) {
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
        .buttonStyle(.cardLink)
    }
}

struct WeekClosingColumn: View {
    let start: Day
    let title: String
    let detail: String
    let closing: WeekClosing?
    var status: WeekClosingStatus?

    private typealias T = WeekClosingText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSectionTitle(title)
            if let status { WeekClosingStatusLine(status: status) }
            VStack(alignment: .leading, spacing: 0) {
                if let closing {
                    WeekClosingSummary(closing: closing)
                    WeekClosingAnalysis(sections: closing.payload.analysis)
                } else {
                    Text(detail).font(.footnote).foregroundStyle(BrandColors.dim).padding(.bottom, DSSpacing.s4)
                }
                NavigationLink(value: TrainerRoute.week(start.iso)) {
                    DSLane(title: T.openTitle, detail: T.openDetail, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
        }
        .padding(WeekClosingConstants.columnInset)
        .brandCard()
    }
}

struct WeekClosingLane: View {
    let week: WeekClosingHeader

    var body: some View {
        NavigationLink(value: TrainerRoute.week(week.start.iso)) {
            DSLane(title: week.title, detail: week.detail, showsChevron: true)
        }
        .buttonStyle(.cardLink)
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
