import SwiftUI
import LoopCore

struct HeatmapCard: View {
    let columns: [[HeatmapCell]]
    let weeks: Int
    let fitsWidth: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var width: Double = 0

    private typealias C = EvolutionConstants

    private var cellSize: Double {
        let visible = Double(fitsWidth ? max(columns.count, 1) : min(max(columns.count, 1), C.heatmapVisibleWeeks))
        return min(max((width - C.heatmapCellSpacing * (visible - 1)) / visible, 1), C.heatmapMaximumCell)
    }

    var body: some View {
        let total = columns.flatMap { $0 }.reduce(0) { $0 + $1.kilometers }
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(alignment: .firstTextBaseline) {
                DSSectionTitle(C.heatmapTitle)
                Text(String(format: C.heatmapTotalFormat, TodayText.decimal(total, fractionDigits: 0), weeks))
                    .font(.caption).foregroundStyle(BrandColors.dim).fixedSize()
            }
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: C.heatmapCellSpacing) {
                    ForEach(Array(columns.enumerated()), id: \.offset) { index, week in
                        VStack(spacing: C.heatmapCellSpacing) {
                            Text(monthLabel(index))
                                .font(.caption2)
                                .foregroundStyle(BrandColors.dim)
                                .fixedSize()
                                .frame(width: cellSize, height: C.heatmapMonthHeight, alignment: .leading)
                            ForEach(week) { cell in
                                square(cell).frame(width: cellSize, height: cellSize)
                            }
                        }
                    }
                }
                .frame(height: C.heatmapMonthHeight + (cellSize + C.heatmapCellSpacing) * 7)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .defaultScrollAnchor(.trailing)
            .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
            .accessibilityHidden(true)
            HStack(spacing: C.heatmapLegendSpacing) {
                Spacer()
                legend(C.heatmapRunLegend) { BrandColors.fitness }
                legend(C.heatmapStrengthLegend) { BrandColors.strength }
                legend(C.heatmapBothLegend) { split(BrandColors.fitness) }
            }
            .font(.caption2)
            .foregroundStyle(BrandColors.dim)
        }
    }

    private func legend(_ text: String, @ViewBuilder swatch: () -> some View) -> some View {
        HStack(spacing: C.heatmapLegendSwatchSpacing) {
            swatch()
                .frame(width: C.heatmapScaleCell, height: C.heatmapScaleCell)
                .clipShape(RoundedRectangle(cornerRadius: C.heatmapCorner, style: .continuous))
            Text(text)
        }
    }

    private func split(_ run: Color) -> some View {
        ZStack {
            run
            HeatmapDiagonal().fill(BrandColors.strength)
        }
    }

    @ViewBuilder
    private func square(_ cell: HeatmapCell) -> some View {
        let shape = RoundedRectangle(cornerRadius: C.heatmapCorner, style: .continuous)
        if cell.isFuture {
            Color.clear
        } else if cell.isRace {
            shape.strokeBorder(BrandColors.accent, lineWidth: C.heatmapRaceBorder)
        } else if cell.kilometers > 0, cell.isStrength {
            split(shade(cell.level)).clipShape(shape)
        } else if cell.kilometers > 0 {
            shape.fill(shade(cell.level))
        } else if cell.isStrength {
            shape.fill(BrandColors.strength)
        } else {
            shape.fill(BrandColors.track).overlay(shape.strokeBorder(BrandColors.heatmapEmptyBorder, lineWidth: 1))
        }
    }

    private func monthLabel(_ index: Int) -> String {
        guard let first = columns[index].first else { return "" }
        if index == 0 {
            let sameMonth = columns.prefix(C.heatmapMonthColumns).allSatisfy { $0.first?.day.month == first.day.month }
            guard sameMonth else { return "" }
        } else if columns[index - 1].first?.day.month == first.day.month {
            return ""
        }
        return EvolutionSummaryText.month(first.day)
    }

    private func shade(_ level: Double) -> Color {
        let minimum = colorScheme == .light ? C.heatmapMinimumOpacityLight : C.heatmapMinimumOpacity
        return BrandColors.fitness.opacity(minimum + (1 - minimum) * level)
    }
}

struct HeatmapDiagonal: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
