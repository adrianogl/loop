import SwiftUI

struct WorkoutBarsChart: View {
    let sections: [WorkoutSection]
    var height = WorkoutBarConstants.compactHeight
    @State private var metric = WorkoutBarMetric.pace
    @State private var selection: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = WorkoutBarConstants

    init(sections: [WorkoutSection], height: CGFloat = WorkoutBarConstants.compactHeight, metric: WorkoutBarMetric = .pace, selection: Int? = nil) {
        self.sections = sections
        self.height = height
        _metric = State(initialValue: metric)
        _selection = State(initialValue: selection)
    }

    var body: some View {
        let groups = WorkoutSectionBuilder.groups(sections)
        let bars = groups.flatMap(\.bars)
        if bars.filter({ !$0.isPause }).count > 1 {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                header(hasHeartRate: bars.contains { !$0.isPause && $0.block.avgHeartRate != nil })
                chart(groups, bars: bars).dynamicTypeSize(...C.largestChartText)
                let legend = WorkoutBarText.legend(bars)
                if !legend.isEmpty { WorkoutBarLegend(items: legend) }
                Text(bars.first { $0.id == selection }.map(WorkoutBarText.sentence) ?? WorkoutBarText.hint(sections))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(selection == nil ? BrandColors.dim : BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func header(hasHeartRate: Bool) -> some View {
        let isStacked = typeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s2)) : AnyLayout(HStackLayout(spacing: DSSpacing.s4))
        return layout {
            VStack(alignment: .leading, spacing: 0) {
                DSSectionTitle(metric == .pace ? C.paceTitle : C.heartRateTitle)
                Text(metric == .pace ? C.paceSubtitle : C.heartRateSubtitle).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if hasHeartRate {
                DSSegmentBar(
                    options: [DSSegmentOption(value: WorkoutBarMetric.pace, title: C.paceOption), DSSegmentOption(value: .heartRate, title: C.heartRateOption)],
                    selection: $metric
                )
                .frame(maxWidth: isStacked ? .infinity : C.toggleWidth)
            }
        }
    }

    private func chart(_ groups: [WorkoutBarGroup], bars: [WorkoutBar]) -> some View {
        let scale = WorkoutBarScale(bars, metric: metric)
        let spacing = bars.count > C.denseBars ? C.denseSpacing : C.barSpacing
        return WeightedRow(
            items: groups.map { group in
                WeightedRow.Item(weight: group.bars.reduce(0) { $0 + WorkoutBarScale.weight($1) }, fixed: CGFloat(group.bars.count - 1) * spacing)
            },
            spacing: C.groupSpacing, minimum: C.minimumGroupWidth
        ) {
            ForEach(groups) { group in
                VStack(spacing: DSSpacing.s1) {
                    caption(WorkoutBarText.average(group.averages, metric: metric), font: BrandFonts.number(C.averageSize)).foregroundStyle(BrandColors.text)
                    WeightedRow(items: group.bars.map { WeightedRow.Item(weight: WorkoutBarScale.weight($0)) }, spacing: spacing) {
                        ForEach(group.bars) { bar($0, scale: scale) }
                    }
                    .frame(height: height)
                    .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    caption(group.title, font: .caption).foregroundStyle(BrandColors.dim)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func caption(_ text: String, font: Font) -> some View {
        Text(" ").font(font).frame(maxWidth: .infinity).overlay {
            Text(text).font(font).lineLimit(1).minimumScaleFactor(C.minimumTextScale)
        }
    }

    private func bar(_ bar: WorkoutBar, scale: WorkoutBarScale) -> some View {
        Button {
            withAnimation(.snappy) { selection = selection == bar.id ? nil : bar.id }
        } label: {
            WorkoutBarMark(fit: bar.fit, isPause: bar.isPause)
                .frame(height: height * scale.share(bar))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .opacity(selection == nil || selection == bar.id ? 1 : C.unselectedOpacity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WorkoutBarText.sentence(bar))
        .accessibilityAddTraits(selection == bar.id ? .isSelected : [])
    }
}
