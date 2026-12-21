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

    var body: some View {
        let total = max(bars.filter { !$0.isRest }.map(\.meters).reduce(0, +), 1)
        let restBars = Double(bars.filter(\.isRest).count)
        let turns = Double(bars.filter(\.turnsAfter).count)
        GeometryReader { proxy in
            let spacing = TrainerConstants.shapeSpacing * Double(max(bars.count - 1, 0) + Int(turns) * 2)
            let width = max(proxy.size.width - spacing - restBars * TrainerConstants.shapeRestWidth - turns * TrainerConstants.turnMarkWidth, 1)
            HStack(alignment: .bottom, spacing: TrainerConstants.shapeSpacing) {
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
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: TrainerConstants.shapeHeight)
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

struct TrainerStepList: View {
    let rows: [TrainerStepRow]
    var bands: [TrainerZoneBand] = []

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                if row.isTurn {
                    turnRow(row)
                } else {
                    stepRow(row)
                }
            }
        }
    }

    private func turnRow(_ row: TrainerStepRow) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.uturn.backward").font(.caption.weight(.bold))
            Text(row.title).font(.footnote.weight(.semibold))
            Spacer(minLength: 6)
            Text(row.detail).font(.footnote.weight(.semibold)).monospacedDigit()
        }
        .foregroundStyle(BrandColors.accent)
        .padding(.horizontal, TrainerConstants.turnRowPadding)
        .padding(.vertical, 8)
        .background(BrandColors.accentGlow, in: RoundedRectangle(cornerRadius: TrainerConstants.turnRowRadius, style: .continuous))
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func stepRow(_ row: TrainerStepRow) -> some View {
        HStack(spacing: 8) {
            if row.isHeader {
                Image(systemName: "repeat").font(.caption2.weight(.semibold)).foregroundStyle(BrandColors.dim)
                Text(row.title).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.text)
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(row.course.map(CourseConstants.color) ?? row.zone.map { BrandColors.zone($0) } ?? TrainerConstants.color(for: row.kind))
                    .frame(width: 10, height: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.title).font(.footnote).foregroundStyle(BrandColors.text)
                    if let subtitle = row.subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                }
            }
            Spacer(minLength: 6)
            Text(row.detail).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
            if let zone = row.zone, !row.isHeader {
                ZoneChip(zone: zone, band: bands.first { $0.zone == zone })
            }
        }
        .padding(.leading, row.isNested ? TrainerConstants.nestedStepInset : 0)
        .padding(.vertical, 7)
        if row.id != rows.last?.id && !row.isHeader && !(rows.first { $0.id == row.id + 1 }?.isTurn ?? false) {
            Divider().overlay(BrandColors.line)
        }
    }
}

struct TrainerStepTimeList: View {
    let rows: [TrainerStepRow]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ForEach(rows) { row in
                HStack(spacing: DSSpacing.s2) {
                    RoundedRectangle(cornerRadius: TrainerConstants.stepTimeSquareCorner)
                        .fill(row.zone.map { BrandColors.zone($0) } ?? TrainerConstants.color(for: row.kind))
                        .frame(width: TrainerConstants.stepTimeSquare, height: TrainerConstants.stepTimeSquare)
                    Text(row.title)
                        .font(.footnote)
                        .foregroundStyle(BrandColors.text)
                        .lineLimit(1)
                    Spacer(minLength: DSSpacing.s2)
                    if row.time != nil, let subtitle = row.subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit()
                    }
                }
            }
        }
        .padding(DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.track, in: .dsInner)
    }
}

