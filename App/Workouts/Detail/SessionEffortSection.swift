import SwiftUI
import WorkoutAnalysis

struct SessionEffortSection: View {
    let review: SessionEffortReview
    @State private var chosen: EffortMetric?
    @State private var selection: Double?
    @Environment(\.dynamicTypeSize) private var typeSize

    @ScaledMetric(relativeTo: .title3) private var textScale = 1.0

    private typealias C = SessionEffortConstants

    init(review: SessionEffortReview, metric: EffortMetric? = nil, selection: Double? = nil) {
        self.review = review
        _selection = State(initialValue: selection)
        _chosen = State(initialValue: metric)
    }

    private var isStacked: Bool { typeSize >= C.stackedTypeSize }
    private var hasPace: Bool { !review.chart.pace.isEmpty }
    private var hasHeartRate: Bool { !review.chart.heartRate.isEmpty }

    private var judgedOnlyByPace: Bool {
        review.onlyShortRepeats || (review.chart.heartRateBands.isEmpty && !review.chart.paceBands.isEmpty)
    }

    private var metric: EffortMetric {
        let wanted = chosen ?? (judgedOnlyByPace ? .pace : .heartRate)
        if wanted == .heartRate, !hasHeartRate { return .pace }
        if wanted == .pace, !hasPace { return .heartRate }
        return wanted
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if let headline = SessionEffortText.headline(review) {
                Text(headline)
                    .font(.headline.weight(.bold).width(.expanded))
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let table = SessionEffortText.table(review) {
                compareTable(table).brandCard().frame(maxWidth: WorkoutDetailConstants.feedbackMaxWidth)
            }
            let groups = SessionEffortText.groups(review)
            if !groups.isEmpty {
                groupTable(groups).brandCard().frame(maxWidth: WorkoutDetailConstants.feedbackMaxWidth)
            }
            if hasPace || hasHeartRate {
                chart
            }
            if let time = review.targetTime {
                targetTime(time)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func compareTable(_ table: EffortCompareTable) -> some View {
        if isStacked {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                ForEach(table.rows, id: \.title) { row in
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        Text(row.title).font(.subheadline.weight(.semibold))
                        stackedValue(table.first, row.first)
                        stackedValue(table.last, row.last)
                        Text(row.difference).font(.footnote).foregroundStyle(BrandColors.dim)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .foregroundStyle(BrandColors.text)
        } else {
            Grid(alignment: .leading, horizontalSpacing: DSSpacing.s4, verticalSpacing: DSSpacing.s2) {
                GridRow {
                    Text("")
                    caption(table.first)
                    caption(table.last)
                    Text("")
                }
                .accessibilityHidden(true)
                ForEach(table.rows, id: \.title) { row in
                    GridRow(alignment: .firstTextBaseline) {
                        Text(row.title).font(.subheadline).foregroundStyle(BrandColors.text)
                        number(row.first, size: C.numberSize).accessibilityLabel("\(table.first), \(row.first)")
                        number(row.last, size: C.numberSize).accessibilityLabel("\(table.last), \(row.last)")
                        Text(row.difference)
                            .font(.footnote)
                            .foregroundStyle(BrandColors.dim)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
            }
        }
    }

    private func stackedValue(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            caption(title)
            number(value, size: C.numberSize)
        }
    }

    @ViewBuilder
    private func groupTable(_ groups: [EffortGroupRow]) -> some View {
        if isStacked {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        groupTitle(group)
                        stackedValue(C.groupPaceHeader, group.pace)
                        stackedValue(groupHeartRateTitle, group.heartRate)
                        status(group)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            Grid(alignment: .leading, horizontalSpacing: DSSpacing.s4, verticalSpacing: DSSpacing.s3) {
                GridRow {
                    Text("")
                    caption(C.groupPaceHeader)
                    caption(groupHeartRateTitle)
                    Text("")
                }
                .accessibilityHidden(true)
                ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                    GridRow(alignment: .firstTextBaseline) {
                        groupTitle(group)
                        number(group.pace, size: C.groupNumberSize).accessibilityLabel("\(C.groupPaceHeader), \(group.pace)")
                        number(group.heartRate, size: C.groupNumberSize).accessibilityLabel("\(groupHeartRateTitle), \(group.heartRate)")
                        status(group)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
            }
        }
    }

    private var groupHeartRateTitle: String {
        review.onlyShortRepeats ? C.maximumHeartRate : C.heartRateOption
    }

    private func groupTitle(_ group: EffortGroupRow) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(group.title).font(.subheadline).foregroundStyle(BrandColors.text)
            if let target = group.target { caption(target) }
        }
    }

    private func status(_ group: EffortGroupRow) -> some View {
        Text(group.status).font(.footnote.weight(.semibold)).foregroundStyle(color(group.tone))
    }

    private func color(_ tone: EffortTone) -> Color {
        switch tone {
        case .good: BrandColors.ready
        case .attention: BrandColors.attentionText
        case .neutral: BrandColors.dim
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(BrandColors.dim)
    }

    private func number(_ text: String, size: CGFloat) -> some View {
        Text(text).font(BrandFonts.number(size * textScale)).foregroundStyle(BrandColors.text).fixedSize()
    }

    private var chartTitle: some View {
        DSSectionTitle(selection.flatMap(review.chart.mark(at:)).map { SessionEffortText.mark($0, short: review.kind == .shortRepeats) } ?? C.chartTitle)
            .lineLimit(isStacked ? nil : 1)
            .minimumScaleFactor(C.markMinimumScale)
            .monospacedDigit()
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s2)) : AnyLayout(HStackLayout(spacing: DSSpacing.s4))
            layout {
                chartTitle.frame(maxWidth: .infinity, alignment: .leading)
                DSSegmentBar(
                    options: [
                        DSSegmentOption(value: EffortMetric.pace, title: C.paceOption, isEnabled: hasPace),
                        DSSegmentOption(value: EffortMetric.heartRate, title: C.heartRateOption, isEnabled: hasHeartRate),
                    ],
                    selection: Binding { metric } set: { chosen = $0 }
                )
                .frame(maxWidth: isStacked ? .infinity : C.toggleWidth)
            }
            SessionEffortChartView(chart: review.chart, metric: metric, selection: $selection)
            let caption = SessionEffortText.caption(review, metric: metric)
            spread([(caption.start, BrandColors.dim), (caption.target ?? "", caption.showsBand ? BrandColors.zone(C.targetColorZone) : BrandColors.dim), (caption.end, BrandColors.dim)])
        }
    }

    private func targetTime(_ time: SessionEffortTargetTime) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(SessionEffortText.timeTitle(review.kind))
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    BrandColors.neutralBar.frame(width: proxy.size.width * time.below / time.total)
                    BrandColors.zone(C.targetColorZone).frame(width: proxy.size.width * time.inside / time.total)
                    BrandColors.zone(C.aboveColorZone).frame(width: proxy.size.width * time.above / time.total)
                }
            }
            .frame(height: C.barHeight)
            .clipShape(Capsule())
            .accessibilityHidden(true)
            spread([
                (String(format: C.belowFormat, SessionEffortText.minutes(time.below)), BrandColors.dim),
                (String(format: C.insideFormat, SessionEffortText.minutes(time.inside)), BrandColors.text),
                (String(format: C.aboveFormat, SessionEffortText.minutes(time.above)), BrandColors.dim),
            ])
        }
    }

    @ViewBuilder
    private func spread(_ items: [(text: String, color: Color)]) -> some View {
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s1)) : AnyLayout(HStackLayout(spacing: DSSpacing.s1))
        layout {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if !isStacked || !item.text.isEmpty {
                    Text(item.text)
                        .foregroundStyle(item.color)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: index == 1 ? nil : .infinity, alignment: index == 2 && !isStacked ? .trailing : .leading)
                        .layoutPriority(index == 1 ? 1 : 0)
                }
            }
        }
        .font(.caption)
    }
}
