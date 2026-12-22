import LoopCore
import SwiftUI

struct EvolutionStrengthSection: View {
    let weeks: [EvolutionStrengthWeek]
    let route: EvolutionRoute?
    @State private var width: CGFloat = 0

    private typealias C = EvolutionStrengthSectionConstants

    private var isLabeled: Bool { weeks.count <= C.labeledWeeks }
    private var column: CGFloat { max(width / CGFloat(max(weeks.count, 1)), C.minimumColumn) }
    private var spacing: CGFloat { isLabeled ? C.wideSpacing : C.narrowSpacing }
    private var peak: Int { max(weeks.map(\.count).max() ?? 0, 1) }

    var body: some View {
        let average = EvolutionStrengthWeek.average(weeks)
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 0) {
                EvolutionSectionLink(title: C.title, route: route)
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(EvolutionSummaryText.sessions(average))
                        .font(BrandFonts.number(C.valueSize))
                        .foregroundStyle(BrandColors.text)
                    Text(average == 1 ? C.averageSingular : C.averagePlural)
                        .font(.caption)
                        .foregroundStyle(BrandColors.dim)
                }
                .accessibilityElement(children: .combine)
            }
            ScrollView(.horizontal) {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in bar(week, index: index) }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .defaultScrollAnchor(.trailing)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
    }

    private func bar(_ week: EvolutionStrengthWeek, index: Int) -> some View {
        VStack(spacing: DSSpacing.s1) {
            if isLabeled {
                Text(week.count > 0 ? "\(week.count)" : " ").foregroundStyle(BrandColors.dim)
            }
            RoundedRectangle(cornerRadius: C.barCorner, style: .continuous)
                .fill(week.count > 0 ? BrandColors.strength : BrandColors.track)
                .frame(height: max(C.minimumBar, C.barsHeight * CGFloat(week.count) / CGFloat(peak)))
                .padding(.horizontal, spacing / 2)
            Text(label(week, index: index))
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: !isLabeled, vertical: true)
                .minimumScaleFactor(C.labelScale)
                .frame(width: column, alignment: isLabeled ? .center : .leading)
        }
        .font(.caption2)
        .lineLimit(1)
        .frame(width: column)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: C.accessibilityFormat, EvolutionSummaryText.shortDay(week.start), week.count))
    }

    private func label(_ week: EvolutionStrengthWeek, index: Int) -> String {
        if isLabeled { return EvolutionSummaryText.shortDay(week.start) }
        guard index > 0, weeks[index - 1].start.month != week.start.month else { return " " }
        return EvolutionSummaryText.month(week.start)
    }
}
