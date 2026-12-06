import Insights
import SwiftUI

struct StreakCard: View {
    let streak: PlanStreakSummary
    let week: PlanWeekResult?

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSCardLabel(T.streakLabel)
            Text(T.streakTitle(streak.current))
                .font(BrandFonts.display(C.titleSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            StreakLaps(done: min(streak.current, C.lapsShown - 1), current: week)
            Text(T.streakDetail(record: streak.record, week: week))
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        .accessibilityElement(children: .combine)
    }
}

struct StreakLaps: View {
    let done: Int
    let current: PlanWeekResult?

    private typealias C = GamificationConstants

    var body: some View {
        HStack(spacing: C.lapSpacing) {
            ForEach(0..<done, id: \.self) { _ in lap(BrandColors.accent) }
            if let current {
                lap(current.counts ? BrandColors.accent : current.canStillCount ? BrandColors.track : BrandColors.attention)
            }
        }
        .padding(.vertical, DSSpacing.s1)
        .accessibilityHidden(true)
    }

    private func lap(_ color: Color) -> some View {
        Capsule()
            .stroke(color, lineWidth: C.lapLine)
            .frame(width: C.lapWidth - C.lapLine, height: C.lapHeight - C.lapLine)
            .padding(C.lapLine / 2)
    }
}
