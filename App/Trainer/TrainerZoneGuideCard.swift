import Charts
import Insights
import SwiftUI

struct TrainerZoneGuideCard: View {
    let trend: TrainerZoneTrend?
    let hasHeartRate: Bool

    @State private var mode: TrainerZoneChartMode
    @State private var shown: Set<Int>
    @State private var selection: Int?

    init(
        trend: TrainerZoneTrend?, hasHeartRate: Bool, mode: TrainerZoneChartMode = .pace,
        zones: Set<Int> = TrainerZoneGuideConstants.defaultZones
    ) {
        self.trend = trend
        self.hasHeartRate = hasHeartRate
        _mode = State(initialValue: mode)
        _shown = State(initialValue: zones)
    }

    private typealias C = TrainerZoneGuideConstants
    private typealias T = TrainerZoneGuideText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if let trend, !trend.weeks.isEmpty {
                let index = min(selection ?? trend.weeks.count - 1, trend.weeks.count - 1)
                let rows = T.rows(trend, week: trend.weeks[index])
                header(trend, index: index)
                DSAnswerHeadline(primary: T.gap(trend, at: index) ?? C.noGoal, secondary: T.fitSummary(rows, mode: mode), level: .subpage)
                DSSegmentBar(options: C.modeOptions, selection: $mode)
                chartBlock(trend, index: index)
                table(rows)
            } else if trend != nil {
                emptyHeader
            } else {
                BrandLoader(size: .mini).frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func header(_ trend: TrainerZoneTrend, index: Int) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(C.thresholdCaption).font(.caption).foregroundStyle(BrandColors.dim)
            HStack(alignment: .lastTextBaseline) {
                Text(TrainerText.pace(trend.weeks[index].threshold))
                    .font(BrandFonts.number(C.bigNumberSize))
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: DSSpacing.s2)
                Text(T.change(trend, at: index)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var emptyHeader: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            Text(C.thresholdCaption).font(.caption).foregroundStyle(BrandColors.dim)
            Text(C.noThresholdValue).font(BrandFonts.number(C.bigNumberSize)).foregroundStyle(BrandColors.dim)
            DSAnswerHeadline(primary: C.noThresholdHeadline, secondary: C.noThresholdDetail, level: .subpage)
        }
    }

    private func chartBlock(_ trend: TrainerZoneTrend, index: Int) -> some View {
        let showsGoal = mode == .pace && shown.contains(4) && trend.goalThreshold != nil
        return VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSExplainedTitle(ExplanationConstants.zonesTitle, items: ExplanationConstants.zones)
            HStack(spacing: DSSpacing.s2) {
                ForEach(C.zones, id: \.self, content: chip)
            }
            chart(trend, index: index, showsGoal: showsGoal)
                .frame(height: C.chartHeight)
            Text(C.chartLegend).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }

    private func chip(_ zone: Int) -> some View {
        let isOn = shown.contains(zone)
        return Button {
            if isOn {
                if shown.count > 1 { shown.remove(zone) }
            } else {
                shown.insert(zone)
            }
        } label: {
            Text(ZoneText.short(zone))
                .font(.footnote.weight(isOn ? .bold : .medium))
                .foregroundStyle(isOn ? BrandColors.text : BrandColors.dim)
                .frame(maxWidth: .infinity, minHeight: C.chipHeight)
                .overlay(Capsule().strokeBorder(isOn ? BrandColors.text : BrandColors.line, lineWidth: C.chipBorder))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(format: isOn ? C.shownZone : C.hiddenZone, ZoneText.short(zone)))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func chart(_ trend: TrainerZoneTrend, index: Int, showsGoal: Bool) -> some View {
        let bands = T.bands(trend, zones: shown, mode: mode)
        let points = T.points(trend, zones: shown, mode: mode)
        let goal = showsGoal ? trend.goalThreshold.map { T.plotted($0, mode: mode) } : nil
        let domain = T.domain(bands: bands, points: points, goal: goal, mode: mode)
        let step = (domain.upperBound - domain.lowerBound) / 3
        let ticks = (0...3).map { domain.lowerBound + Double($0) * step }
        return Chart {
            ForEach(bands) { band in
                AreaMark(
                    x: .value(C.weekAxis, band.index), yStart: .value(C.valueAxis, band.low), yEnd: .value(C.valueAxis, band.high),
                    series: .value(C.valueAxis, "band-\(band.zone)")
                )
                .foregroundStyle(BrandColors.zone(band.zone).opacity(C.bandOpacity))
            }
            RuleMark(x: .value(C.weekAxis, index))
                .foregroundStyle(BrandColors.text.opacity(C.selectionOpacity))
                .lineStyle(StrokeStyle(lineWidth: 1))
            ForEach(points) { point in
                LineMark(x: .value(C.weekAxis, point.index), y: .value(C.valueAxis, point.value), series: .value(C.valueAxis, point.series))
                    .foregroundStyle(BrandColors.text.opacity(shown.count > 1 && point.zone != shown.max() ? C.dimLineOpacity : 1))
                    .lineStyle(StrokeStyle(lineWidth: C.lineWidth, lineCap: .round, lineJoin: .round))
                if point.index == index {
                    PointMark(x: .value(C.weekAxis, point.index), y: .value(C.valueAxis, point.value))
                        .foregroundStyle(BrandColors.text)
                        .symbolSize(C.pointSize)
                }
            }
            if let goal {
                RuleMark(y: .value(C.valueAxis, goal))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: C.goalDash))
                    .annotation(position: .top, alignment: .trailing, spacing: 2) {
                        Text(T.goalLine(abs(goal))).font(.caption2.weight(.semibold)).foregroundStyle(BrandColors.dim)
                    }
            }
        }
        .chartXScale(domain: -0.3...(Double(trend.weeks.count - 1) + 0.3))
        .chartYScale(domain: domain)
        .chartYAxis {
            AxisMarks(position: .leading, values: ticks) { value in
                AxisGridLine().foregroundStyle(BrandColors.line)
                AxisValueLabel {
                    if let number = value.as(Double.self) { Text(T.axisLabel(number, mode: mode)).foregroundStyle(BrandColors.dim) }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: T.monthStarts(trend)) { value in
                AxisValueLabel(anchor: .topLeading, collisionResolution: .disabled) {
                    if let position = value.as(Int.self), trend.weeks.indices.contains(position) {
                        Text(T.month(trend.weeks[position].start)).foregroundStyle(BrandColors.dim)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onTapGesture { location in
                        guard let frame = proxy.plotFrame else { return }
                        let x = location.x - geometry[frame].origin.x
                        guard let value: Double = proxy.value(atX: x) else { return }
                        selection = min(max(Int(value.rounded()), 0), trend.weeks.count - 1)
                    }
            }
        }
        .accessibilityLabel(T.weekLabel(trend.weeks[index]))
    }

    private func table(_ rows: [TrainerZoneRow]) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: C.tableTitle) {
                ForEach(rows) { row in
                    let isPace = mode == .pace
                    let has = isPace ? row.hasPace : row.hasHeartRate
                    let note = isPace ? row.paceNote : row.heartRateNote
                    DSLane(title: ZoneText.short(row.zone), detail: nil) {
                        HStack(spacing: DSSpacing.s3) {
                            Text(isPace ? row.paceTarget : (hasHeartRate ? row.heartRateTarget : C.empty))
                                .font(.subheadline).foregroundStyle(BrandColors.dim).monospacedDigit()
                            Spacer(minLength: 0)
                            value(isPace ? row.pace : row.heartRate, note: note, has: has)
                        }
                    }
                }
            }
            if !hasHeartRate { Text(C.noThreshold).font(.caption).foregroundStyle(BrandColors.dim) }
            Text(C.footnote).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }

    private func value(_ text: String, note: String?, has: Bool) -> some View {
        let shown = has && note != nil ? T.fitMark(note, has: has) : text + (has ? " " + T.fitMark(note, has: has) : "")
        return Text(shown)
            .font(BrandFonts.number(DSLaneConstants.valueSize))
            .foregroundStyle(!has ? BrandColors.dim : note == nil ? BrandColors.text : BrandColors.attentionText)
            .lineLimit(1)
    }
}
