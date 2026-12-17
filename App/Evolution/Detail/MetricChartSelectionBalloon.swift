import SwiftUI

struct MetricChartSelectionBalloon: View {
    let selection: MetricChartSelection

    private typealias G = GarminComparisonConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(GarminComparisonText.selectionDate(selection.date))
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
            if selection.loop != nil || selection.garmin != nil {
                pair(loop: selection.loop, garmin: selection.garmin)
                    .font(.caption.weight(.semibold))
            }
            if let loop = selection.loop, let garmin = selection.garmin {
                Text(GarminComparisonText.selectionGap(garmin - loop))
                    .font(.caption2)
                    .foregroundStyle(BrandColors.text)
            }
            if selection.loopLastYear != nil || selection.garminLastYear != nil {
                (Text(G.lastYearSelectionTitle + ": ").foregroundStyle(BrandColors.dim)
                    + pair(loop: selection.loopLastYear, garmin: selection.garminLastYear))
                    .font(.caption2)
            }
        }
        .padding(.horizontal, DSSpacing.s2)
        .padding(.vertical, DSSpacing.s1)
        .background(BrandColors.card, in: RoundedRectangle(cornerRadius: DSRadius.small))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.small).strokeBorder(BrandColors.cardBorder))
        .fixedSize()
    }

    private func pair(loop: Double?, garmin: Double?) -> Text {
        var text = Text("")
        if let loop {
            text = text + Text(G.loopName + " ").foregroundStyle(BrandColors.dim)
                + Text(WorkoutListModel.clockText(loop)).foregroundStyle(BrandColors.accent)
        }
        if let garmin {
            if loop != nil { text = text + Text(G.separator).foregroundStyle(BrandColors.dim) }
            text = text + Text(G.name + " ").foregroundStyle(BrandColors.dim)
                + Text(WorkoutListModel.clockText(garmin)).foregroundStyle(BrandColors.garmin)
        }
        return text
    }
}
