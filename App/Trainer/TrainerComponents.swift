import Insights
import Metrics
import SwiftUI
import LoopCore

struct TrainerDayTagView: View {
    let tag: TrainerDayTag

    var body: some View {
        DSChip(text: tag.text, tone: tone)
    }

    private var tone: DSTone {
        switch tag.style {
        case .plain: .neutral
        case .strength: .neutral
        case .attention: .attention
        }
    }
}

struct TrainerDayLineView: View {
    let line: TrainerDayLine
    let titleFont: Font

    var body: some View {
        Text(line.title)
            .font(titleFont.weight(.semibold))
            .foregroundStyle(BrandColors.text)
        if !line.detail.isEmpty {
            Text(line.detail).font(.caption).foregroundStyle(BrandColors.dim)
        }
        if !line.tags.isEmpty {
            DSFlowLayout(spacing: TrainerConstants.tagSpacing) {
                ForEach(line.tags) { TrainerDayTagView(tag: $0) }
            }
            .padding(.top, 2)
        }
    }
}

struct TrainerShapeChart: View {
    let bars: [TrainerShapeBar]
    var height: CGFloat = TrainerConstants.shapeHeight
    var alignment: VerticalAlignment = .bottom

    var body: some View {
        let total = max(bars.filter { !$0.isRest }.map(\.meters).reduce(0, +), 1)
        let restBars = Double(bars.filter(\.isRest).count)
        let turns = Double(bars.filter(\.turnsAfter).count)
        GeometryReader { proxy in
            let spacing = TrainerConstants.shapeSpacing * Double(max(bars.count - 1, 0) + Int(turns) * 2)
            let width = max(proxy.size.width - spacing - restBars * TrainerConstants.shapeRestWidth - turns * TrainerConstants.turnMarkWidth, 1)
            HStack(alignment: alignment, spacing: TrainerConstants.shapeSpacing) {
                ForEach(bars) { bar in
                    shape(bar)
                        .frame(
                            width: bar.isRest ? TrainerConstants.shapeRestWidth : max(width * bar.meters / total, TrainerConstants.shapeMinimumWidth),
                            height: proxy.size.height * heightFraction(bar)
                        )
                    if bar.turnsAfter {
                        Capsule()
                            .fill(BrandColors.text)
                            .frame(width: TrainerConstants.turnMarkWidth, height: proxy.size.height)
                            .accessibilityLabel(TrainerText.turnTitle)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: Alignment(horizontal: .leading, vertical: alignment))
        }
        .frame(height: height)
    }

    @ViewBuilder
    private func shape(_ bar: TrainerShapeBar) -> some View {
        let shape = RoundedRectangle(cornerRadius: 2)
        if bar.course == nil, BrandColors.zoneStriped(bar.zone) {
            shape.dsStriped(color(bar), stripe: BrandColors.zoneStripe)
        } else {
            shape.fill(color(bar))
        }
    }

    private func color(_ bar: TrainerShapeBar) -> Color {
        guard let course = bar.course, !bar.isRest else { return bar.zone.map { BrandColors.zone($0) } ?? TrainerConstants.color(for: bar.kind) }
        return CourseConstants.color(for: course)
    }

    private func heightFraction(_ bar: TrainerShapeBar) -> Double {
        guard let course = bar.course, !bar.isRest else { return TrainerConstants.shapeHeight(for: bar.kind) }
        return CourseConstants.shapeHeight(for: course)
    }
}
