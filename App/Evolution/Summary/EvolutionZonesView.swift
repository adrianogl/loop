import Insights
import SwiftUI

struct EvolutionZonesView: View {
    let shift: ZoneShift?
    let period: MetricPeriod

    private typealias C = EvolutionZonesConstants

    var body: some View {
        if let shift {
            EvolutionZonesChart(shift: shift, period: period)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                EvolutionSectionLink(title: C.title, route: .running, explanation: ExplanationConstants.zones)
                Text(C.empty).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
    }
}

struct EvolutionZonesChart: View {
    let shift: ZoneShift
    let period: MetricPeriod

    private typealias C = EvolutionZonesConstants

    private var scale: EvolutionZoneScale { .fitting(shift.now + (shift.before ?? [])) }
    private var valuesWidth: CGFloat { shift.before == nil ? C.nowWidth : C.shiftWidth }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 0) {
                EvolutionSectionLink(title: C.title, route: .running, explanation: ExplanationConstants.zones)
                figures
                Text(caption).font(.caption).foregroundStyle(BrandColors.dim)
            }
            if shift.before != nil { legend }
            VStack(spacing: 0) {
                ForEach(shift.now.indices, id: \.self) { row($0) }
                axis
            }
        }
    }

    private var caption: String {
        guard shift.before != nil, let before = C.beforeCaptions[period] else { return C.easy }
        return String(format: C.comparedFormat, C.easy, before)
    }

    private var figures: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            if let before = shift.easyBefore {
                Text(percent(before)).font(BrandFonts.number(C.valueSize)).foregroundStyle(BrandColors.dim)
                Text(C.arrow).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Text(percent(shift.easyNow)).font(BrandFonts.number(C.valueSize)).foregroundStyle(color(shift.easyTrend))
            if let trend = shift.easyTrend.shown, let word = C.trendWords[shift.easyTrend] {
                DSDelta(text: word, trend: trend)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var legend: some View {
        HStack(spacing: DSSpacing.s3) {
            HStack(spacing: DSSpacing.s1) {
                RoundedRectangle(cornerRadius: C.barCorner, style: .continuous)
                    .fill(BrandColors.neutralBar)
                    .frame(width: C.legendBarWidth, height: C.legendBarHeight)
                Text(C.nowLegend)
            }
            HStack(spacing: DSSpacing.s1) {
                Rectangle().fill(BrandColors.text).frame(width: C.markerWidth, height: C.legendMarkerHeight)
                Text(C.beforeLegends[period] ?? "")
            }
        }
        .font(.caption2)
        .foregroundStyle(BrandColors.dim)
        .accessibilityHidden(true)
    }

    private func row(_ index: Int) -> some View {
        let now = shift.now[index]
        let before = shift.before?[index]
        return HStack(spacing: DSSpacing.s2) {
            Text(String(format: C.zoneFormat, index + 1))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .frame(width: C.zoneWidth, alignment: .leading)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    ForEach(scale.marks, id: \.self) { mark in
                        Rectangle().fill(BrandColors.line)
                            .frame(width: 1, height: proxy.size.height)
                            .offset(x: position(mark, in: proxy.size.width))
                    }
                    RoundedRectangle(cornerRadius: C.barCorner, style: .continuous)
                        .fill(BrandColors.zone(index + 1))
                        .frame(width: position(now, in: proxy.size.width), height: C.barHeight)
                    if let before {
                        Rectangle().fill(BrandColors.text)
                            .frame(width: C.markerWidth, height: C.markerHeight)
                            .offset(x: position(before, in: proxy.size.width) - C.markerWidth / 2)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            values(now: now, before: before, trend: shift.trend(zone: index))
        }
        .frame(height: C.rowHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(index, now: now, before: before))
    }

    private func values(now: Double, before: Double?, trend: IndicatorTrend) -> some View {
        HStack(spacing: DSSpacing.s1) {
            if let before {
                Text(percent(before)).foregroundStyle(BrandColors.dim).frame(maxWidth: .infinity, alignment: .trailing)
                Text(C.arrow).font(.caption).foregroundStyle(BrandColors.dim).frame(width: C.arrowWidth)
            }
            Text(percent(now)).foregroundStyle(color(trend)).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(BrandFonts.number(C.rowValueSize))
        .lineLimit(1)
        .frame(width: valuesWidth)
    }

    private var axis: some View {
        HStack(spacing: DSSpacing.s2) {
            Color.clear.frame(width: C.zoneWidth)
            GeometryReader { proxy in
                ForEach(scale.marks, id: \.self) { mark in
                    Text(percent(mark))
                        .font(.caption2)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize()
                        .position(x: position(mark, in: proxy.size.width), y: proxy.size.height / 2)
                }
            }
            Color.clear.frame(width: valuesWidth)
        }
        .frame(height: C.axisHeight)
        .accessibilityHidden(true)
    }

    private func position(_ value: Double, in width: CGFloat) -> CGFloat {
        width * value / scale.maximum
    }

    private func percent(_ value: Double) -> String {
        String(format: C.percentFormat, Int(value.rounded()))
    }

    private func color(_ trend: IndicatorTrend) -> Color {
        switch trend {
        case .better, .worse: DSDelta.textColor(trend.ds)
        case .same, .unknown: BrandColors.text
        }
    }

    private func accessibilityText(_ index: Int, now: Double, before: Double?) -> String {
        guard let before else { return String(format: C.accessibilityNowFormat, index + 1, Int(now.rounded())) }
        return String(format: C.accessibilityShiftFormat, index + 1, Int(before.rounded()), Int(now.rounded()))
    }
}
