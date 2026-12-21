import SwiftUI
import LoopCore

struct HeatmapCard: View {
    let columns: [[HeatmapCell]]
    @Environment(\.colorScheme) private var colorScheme

    private typealias C = EvolutionConstants

    var body: some View {
        let total = columns.flatMap { $0 }.reduce(0) { $0 + $1.kilometers }
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                DSSectionTitle(C.heatmapTitle)
                Spacer()
                Text(String(format: C.heatmapTotalFormat, TodayText.decimal(total, fractionDigits: 0))).font(.caption).foregroundStyle(BrandColors.dim)
            }
            HStack(alignment: .top, spacing: 6) {
                VStack(spacing: C.heatmapCellSpacing) {
                    Color.clear.frame(height: 12)
                    ForEach(Array(WeekStart.current.ordered(C.heatmapWeekdayLabels).enumerated()), id: \.offset) { _, label in
                        Text(label)
                            .font(.system(size: C.heatmapWeekdayFontSize))
                            .foregroundStyle(BrandColors.dim)
                            .frame(maxHeight: .infinity)
                    }
                }
                .frame(width: C.heatmapLabelWidth)
                HStack(alignment: .top, spacing: C.heatmapCellSpacing) {
                    ForEach(Array(columns.enumerated()), id: \.offset) { index, week in
                        VStack(spacing: C.heatmapCellSpacing) {
                            Text(monthLabel(index))
                                .font(.caption2)
                                .foregroundStyle(BrandColors.dim)
                                .fixedSize()
                                .frame(height: 12, alignment: .leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            ForEach(week) { cell in
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(color(cell))
                                    .overlay(RoundedRectangle(cornerRadius: 2, style: .continuous).strokeBorder(emptyBorder(cell), lineWidth: 1))
                                    .aspectRatio(1, contentMode: .fit)
                            }
                        }
                    }
                }
            }
            HStack {
                Spacer()
                Text(C.heatmapLess)
                ForEach(C.heatmapScaleSteps, id: \.self) { step in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(step == 0 ? BrandColors.track : shade(step))
                        .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(step == 0 ? BrandColors.heatmapEmptyBorder : .clear, lineWidth: 1))
                        .frame(width: C.heatmapScaleCell, height: C.heatmapScaleCell)
                }
                Text(C.heatmapMore)
            }
            .font(.caption2)
            .foregroundStyle(BrandColors.dim)
        }
    }

    private func monthLabel(_ index: Int) -> String {
        guard let first = columns[index].first else { return "" }
        if index > 0, let previous = columns[index - 1].first, previous.day.month == first.day.month { return "" }
        let formatter = DateFormatter()
        formatter.locale = WorkoutConstants.locale
        formatter.dateFormat = C.heatmapMonthFormat
        return formatter.string(from: first.day.chartDate).replacingOccurrences(of: ".", with: "")
    }

    private func color(_ cell: HeatmapCell) -> Color {
        if cell.isFuture { return .clear }
        if cell.kilometers <= 0 { return BrandColors.track }
        return shade(cell.level)
    }

    private func shade(_ level: Double) -> Color {
        let minimum = colorScheme == .light ? C.heatmapMinimumOpacityLight : C.heatmapMinimumOpacity
        return BrandColors.text.opacity(minimum + (1 - minimum) * level)
    }

    private func emptyBorder(_ cell: HeatmapCell) -> Color {
        !cell.isFuture && cell.kilometers <= 0 ? BrandColors.heatmapEmptyBorder : .clear
    }
}
