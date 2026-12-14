import Insights
import Metrics
import SwiftUI
import TrainingCore

struct TrainerDayTagView: View {
    let tag: TrainerDayTag

    var body: some View {
        DSChip(text: tag.text, tone: tone)
    }

    private var tone: DSTone {
        switch tag.style {
        case .plain: .neutral
        case .strength: .strength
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

struct TrainerDayRowView: View {
    let row: TrainerDayRow
    let isToday: Bool
    var isNext = false

    var body: some View {
        let workout = row.workout
        let highlighted = isToday || isNext
        let shape = RoundedRectangle(cornerRadius: TrainerConstants.dayRowCorner, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            summary(row)
            ForEach(row.strength) { line in
                Divider().overlay(BrandColors.line).padding(.leading, TrainerConstants.dayDateWidth + 10)
                TrainerStrengthLineView(line: line)
            }
            if workout.kind != .off || !row.strength.isEmpty {
                CardLinkFooter(title: CardLinkConstants.details)
            }
        }
        .padding(BrandConstants.cardPadding)
        .background(highlighted ? BrandColors.accentGlow : BrandColors.card, in: shape)
        .overlay {
            if row.isChanged {
                shape.strokeBorder(BrandColors.attention.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            } else {
                shape.strokeBorder(highlighted ? BrandColors.accent.opacity(0.6) : BrandColors.cardBorder, lineWidth: 1)
            }
        }
        .opacity(workout.kind == .off ? 0.55 : 1)
        .contentShape(shape)
    }

    private func summary(_ row: TrainerDayRow) -> some View {
        let workout = row.workout
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(TrainerText.weekdayShort(workout.day))
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                Text("\(workout.day.day)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
            }
            .frame(width: TrainerConstants.dayDateWidth, alignment: .leading)
            kindBar(workout.kind)
            VStack(alignment: .leading, spacing: 2) {
                TrainerDayLineView(
                    line: TrainerText.dayLine(
                        workout, longStage: row.longStage, estimate: row.estimate, postponed: row.postponed, run: row.run, hosted: row.hosted
                    ),
                    titleFont: .subheadline
                )
                if row.run == nil, let times = TrainerText.stepTimeLine(workout) {
                    Text(times).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
            }
            Spacer(minLength: 6)
            if isNext {
                TrainerNextPill()
            } else if let status = TrainerText.status(for: row) {
                Text(status.text)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TrainerConstants.color(for: status.tone))
            }
        }
    }

    @ViewBuilder
    private func kindBar(_ kind: TrainerDayKind) -> some View {
        let color = TrainerConstants.color(for: kind)
        RoundedRectangle(cornerRadius: 3)
            .fill(kind == .optionalEasy ? color.opacity(0.45) : color)
            .frame(width: TrainerConstants.dayBarWidth)
            .frame(maxHeight: .infinity)
    }
}

struct TrainerWeekStrip: View {
    let cells: [TrainerWeekCell]
    let onToggleLight: (Day) -> Void
    let onSelect: (Day) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TrainerConstants.stripSpacing) {
                    ForEach(cells) { cell in
                        TrainerWeekCellView(cell: cell)
                            .onTapGesture { if let start = cell.start { onSelect(start) } }
                            .contextMenu {
                                if let start = cell.start, !cell.isPast {
                                    Button(cell.isLight ? TrainerText.unmarkLight : TrainerText.markLight) { onToggleLight(start) }
                                }
                            }
                    }
                }
            }
            DSFlowLayout(spacing: 12) {
                ForEach(TrainerText.phases, id: \.0) { phase, name in
                    HStack(spacing: 5) {
                        Capsule().fill(TrainerConstants.color(for: phase)).frame(width: 9, height: 4)
                        Text(name).font(.caption2).foregroundStyle(BrandColors.dim)
                    }
                }
            }
        }
    }
}

struct TrainerWeekCellView: View {
    let cell: TrainerWeekCell

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous)
        VStack(alignment: .leading, spacing: 2) {
            Capsule()
                .fill(cell.phase.map(TrainerConstants.color(for:)) ?? BrandColors.accentFill)
                .frame(height: 4)
                .padding(.bottom, 3)
            Text(cell.title).font(.caption2).foregroundStyle(cell.isRace ? BrandColors.accent : BrandColors.dim)
            Text(cell.kilometers).font(BrandFonts.number(13)).foregroundStyle(cell.isRace ? BrandColors.accent : BrandColors.text)
            Text(cell.detail).font(.caption2).foregroundStyle(cell.isRace ? BrandColors.accent : BrandColors.dim)
        }
        .padding(6)
        .frame(width: TrainerConstants.stripCellWidth, alignment: .leading)
        .background(cell.isRace ? BrandColors.accentGlow : cell.isCurrent ? BrandColors.accentGlow : BrandColors.track, in: shape)
        .overlay {
            if cell.isChanged {
                shape.strokeBorder(BrandColors.attention.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            } else if cell.isCurrent {
                shape.strokeBorder(BrandColors.accent.opacity(0.7), lineWidth: 1)
            }
        }
        .opacity(cell.isPast ? 0.6 : 1)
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
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color(bar))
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

    private func color(_ bar: TrainerShapeBar) -> Color {
        guard let course = bar.course, !bar.isRest else { return TrainerConstants.color(for: bar.kind) }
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

struct TrainerChangeRow: View {
    let change: TrainerChange

    var body: some View {
        let style = TrainerConstants.style(for: change.kind)
        let color = TrainerConstants.color(for: style.tone)
        HStack(alignment: .top, spacing: 8) {
            Text(style.symbol)
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(color)
                .frame(width: TrainerConstants.changeSymbolSize, height: TrainerConstants.changeSymbolSize)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(change.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                if let before = change.before, let after = change.after {
                    (Text(before).strikethrough().foregroundStyle(BrandColors.dim)
                        + Text(" → ").foregroundStyle(BrandColors.dim)
                        + Text(after).fontWeight(.semibold).foregroundStyle(BrandColors.accent))
                        .font(.footnote)
                } else if let after = change.after {
                    Text(after).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.accent)
                }
                Text(change.reason).font(.caption).foregroundStyle(BrandColors.text.opacity(0.8))
            }
            Spacer(minLength: 0)
        }
    }
}

struct TrainerVersionCard: View {
    let version: TrainerVersion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    DSCardLabel(TrainerText.versionTitle(version))
                    Spacer()
                    Text(TrainerText.triggerText(version.trigger)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                Text(version.summary).font(.footnote).foregroundStyle(BrandColors.text)
                if case .request(let request) = version.trigger, !request.text.isEmpty {
                    Text(request.text)
                        .font(.footnote.italic())
                        .foregroundStyle(BrandColors.text.opacity(0.85))
                        .padding(.leading, 10)
                        .overlay(alignment: .leading) { Rectangle().fill(BrandColors.accent).frame(width: 3) }
                }
            }
            .brandCard()
            if version.changes.isEmpty {
                Text(TrainerText.noChanges).font(.footnote).foregroundStyle(BrandColors.dim)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(version.changes.enumerated()), id: \.offset) { index, change in
                        if index > 0 { Divider().overlay(BrandColors.line) }
                        TrainerChangeRow(change: change)
                    }
                }
                .brandCard()
            }
        }
    }
}
