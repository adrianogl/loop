import SwiftUI

struct WorkoutBarsChart: View {
    let sections: [WorkoutSection]
    let easyHeartRate: ClosedRange<Int>?
    let height: CGFloat
    @State private var metric: WorkoutBarMetric
    @State private var selection: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = WorkoutBarConstants

    init(sections: [WorkoutSection], easyHeartRate: ClosedRange<Int>? = nil, height: CGFloat = WorkoutBarConstants.compactHeight, metric: WorkoutBarMetric = .pace, selection: Int? = nil) {
        self.sections = sections
        self.easyHeartRate = easyHeartRate
        self.height = height
        _metric = State(initialValue: metric)
        _selection = State(initialValue: selection)
    }

    var body: some View {
        let groups = WorkoutSectionBuilder.groups(sections)
        let bars = groups.flatMap(\.bars)
        if bars.filter({ !$0.isPause }).count > 1 {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.tight) {
                    header(hasHeartRate: bars.contains { !$0.isPause && $0.block.avgHeartRate != nil })
                    if let result = WorkoutChartText.result(sections) {
                        (Text(result.lead).fontWeight(.semibold).foregroundStyle(BrandColors.text) + Text(result.rest.isEmpty ? "" : " " + result.rest).foregroundStyle(BrandColors.dim))
                            .font(.subheadline.monospacedDigit())
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                WorkoutPaceHeartRatePlot(sections: sections, groups: groups, easyHeartRate: easyHeartRate, height: height, metric: metric, selection: $selection)
                    .dynamicTypeSize(...C.largestChartText)
                let legend = WorkoutBarText.legend(bars)
                if !legend.isEmpty, metric == .pace { WorkoutBarLegend(items: legend) }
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
            DSSectionTitle(C.chartTitle).frame(maxWidth: .infinity, alignment: .leading)
            if hasHeartRate {
                DSSegmentBar(
                    options: [DSSegmentOption(value: WorkoutBarMetric.pace, title: C.paceOption), DSSegmentOption(value: .heartRate, title: C.heartRateOption)],
                    selection: $metric
                )
                .frame(maxWidth: isStacked ? .infinity : C.toggleWidth)
            }
        }
    }
}
