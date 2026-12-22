import LoopCore
import SwiftUI

struct WorkoutPeriodHeader: View {
    let period: ClosedRange<Day>
    let summary: WorkoutPeriodSummary
    let onClear: () -> Void

    private typealias C = WorkoutCalendarConstants

    private var isRange: Bool { period.lowerBound != period.upperBound }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(WorkoutCalendarText.title(period)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Spacer(minLength: 0)
                if isRange {
                    Button(C.clear, action: onClear)
                        .buttonStyle(.plain)
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.dim)
                        .accessibilityLabel(C.clearLabel)
                }
            }
            if isRange, summary.runs > 0 {
                HStack(alignment: .top, spacing: DSSpacing.s2) {
                    ForEach(WorkoutCalendarText.stats(summary)) { stat in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(stat.value).font(BrandFonts.number(C.statSize)).foregroundStyle(BrandColors.text)
                            Text(stat.label).font(.caption).foregroundStyle(BrandColors.dim)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(C.scale)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .padding(.top, DSSpacing.s3)
        .padding(.bottom, DSSpacing.s2)
    }
}
