import FITReader
import SwiftUI
import WorkoutAnalysis

struct BlocksSection: View {
    let blocks: [WorkoutBlock]
    let bars: [BlockBar]
    let kilometers: [Int: [WorkoutBlock]]
    let kilometerBars: [Int: [BlockBar]]
    let showsTarget: Bool
    var workoutName: String? = nil
    @State private var expanded: Set<Int> = []

    private var noun: BlockName? { BlockNaming.workoutNoun(blocks, workoutName: workoutName) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.bottom, 4)
            let noun = noun
            let sections = BlockNaming.sections(blocks, noun: noun)
            ForEach(Array(sections.enumerated()), id: \.offset) { sectionIndex, section in
                sectionHeader(section.title, first: sectionIndex == 0)
                if section.stridesAtEnd, let summary = StridesSummaryBuilder.summary(section.positions, blocks: blocks, bars: bars) {
                    stridesRows(summary)
                } else {
                    blockRows(section.positions, noun: noun)
                }
            }
            if showsTarget || hasFlat {
                legend.padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func blockRows(_ positions: [Int], noun: BlockName?) -> some View {
        ForEach(Array(positions.enumerated()), id: \.element) { index, position in
            if index > 0 { Divider().overlay(BrandColors.line) }
            row(position: position, block: blocks[position], noun: noun)
            let rows = kilometers[position] ?? []
            ForEach(Array(rows.enumerated()), id: \.offset) { kmIndex, kilometer in
                let rowBars = kilometerBars[position] ?? []
                VStack(alignment: .leading, spacing: 2) {
                    line(
                        kilometer, bar: rowBars.indices.contains(kmIndex) ? rowBars[kmIndex] : nil, indent: WorkoutDetailConstants.kilometerIndent,
                        title: BlockNaming.kilometerLabel(rows, index: kmIndex)
                    )
                    if let elevation = KilometerElevationBuilder.elevation(kilometer) {
                        elevationLine(elevation)
                    }
                    if let wind = KilometerWindBuilder.wind(kilometer) {
                        windLine(wind)
                    }
                }
                .padding(.vertical, 5)
            }
        }
    }

    private func stridesRows(_ summary: StridesSummary) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(summary.title)
                        .font(.footnote)
                        .foregroundStyle(BrandColors.text.opacity(0.85))
                    if let target = summary.target {
                        Text(target)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(BrandColors.dim)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: WorkoutDetailConstants.labelColumnWidth, alignment: .leading)
                BlockBarView(bar: summary.bar, color: BrandColors.accentFill)
                Text(summary.paceText ?? WorkoutDetailConstants.missingValue)
                    .font(BrandFonts.number(15))
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: WorkoutDetailConstants.valueColumnWidth, alignment: .trailing)
                Text(StridesSummaryConstants.averageLabel)
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .lineLimit(1)
                    .frame(width: WorkoutDetailConstants.heartRateColumnWidth, alignment: .trailing)
                if showsTarget {
                    Text(statusMark(summary.status))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(statusColor(summary.status))
                        .frame(width: WorkoutDetailConstants.dotColumnWidth)
                }
            }
            HStack(spacing: WorkoutDetailConstants.stridePaceSpacing) {
                ForEach(Array(summary.paces.enumerated()), id: \.offset) { _, pace in
                    VStack(spacing: 1) {
                        Text(pace.pace)
                            .font(BrandFonts.number(13))
                            .foregroundStyle(BrandColors.text)
                        Text(pace.ordinal)
                            .font(.caption2)
                            .foregroundStyle(BrandColors.dim)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DSSpacing.tight)
                    .background(BrandColors.track, in: RoundedRectangle(cornerRadius: DSRadius.small))
                }
            }
            Text(summary.note)
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, WorkoutDetailConstants.rowPadding)
        .accessibilityElement(children: .combine)
    }

    private func row(position: Int, block: WorkoutBlock, noun: BlockName?) -> some View {
        let bar = bars.indices.contains(position) ? bars[position] : nil
        let canExpand = blocks.count > 1 && (block.laps.count > 1 || (showsTarget && block.prescribed != nil))
        let isRecovery = block.kind == .recovery
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                line(block, bar: bar, indent: 0, noun: noun)
                if canExpand { CardDisclosure(expanded: expanded.contains(position)) }
            }
            if block.prescribed == nil, let wind = KilometerWindBuilder.wind(block) {
                windLine(wind)
            }
            if expanded.contains(position) {
                details(block)
            }
        }
        .padding(.vertical, isRecovery ? WorkoutDetailConstants.recoveryRowPadding : WorkoutDetailConstants.rowPadding)
        .opacity(block.status == .notExecuted ? 0.4 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            guard canExpand else { return }
            withAnimation(.snappy) {
                if expanded.contains(position) { expanded.remove(position) } else { expanded.insert(position) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(canExpand ? .isButton : [])
    }

    private func elevationLine(_ elevation: KilometerElevation) -> some View {
        HStack(spacing: 8) {
            Text(String(format: WorkoutDetailConstants.climbFormat, elevation.climb)).fontWeight(.semibold).foregroundStyle(BrandColors.text)
            Text(String(format: WorkoutDetailConstants.descentFormat, elevation.descent)).fontWeight(.semibold).foregroundStyle(BrandColors.dim)
            Text(WorkoutDetailConstants.flatPaceLabel).foregroundStyle(BrandColors.dim)
                + Text(" " + elevation.flatPace).fontWeight(.semibold).foregroundStyle(BrandColors.text)
        }
        .font(.caption2.monospacedDigit())
        .padding(.leading, WorkoutDetailConstants.labelColumnWidth + 8)
    }

    private func windLine(_ wind: KilometerWind) -> some View {
        HStack(spacing: 6) {
            Image(systemName: wind.headwind ? WorkoutDetailConstants.headwindSymbol : WorkoutDetailConstants.tailwindSymbol)
                .foregroundStyle(wind.headwind ? BrandColors.attentionText : BrandColors.dim)
            Text("\(wind.headwind ? WorkoutDetailConstants.headwindLabel : WorkoutDetailConstants.tailwindLabel), \(wind.speedText)")
                .foregroundStyle(BrandColors.dim)
            Text(wind.calmPace + " " + WorkoutDetailConstants.calmPaceLabel).fontWeight(.semibold).foregroundStyle(BrandColors.text)
        }
        .font(.caption2.monospacedDigit())
        .padding(.leading, WorkoutDetailConstants.labelColumnWidth + 8)
        .accessibilityElement(children: .combine)
    }

    private func sectionHeader(_ title: String, first: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(BrandColors.dim)
                .fixedSize()
            Rectangle().fill(BrandColors.line).frame(height: 1)
        }
        .padding(.top, first ? 6 : 18)
        .padding(.bottom, 4)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: WorkoutDetailConstants.labelColumnWidth, height: 1)
            Text(showsTarget ? WorkoutDetailConstants.blocksHeaderPace : "")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(WorkoutDetailConstants.blocksHeaderValue)
                .frame(width: WorkoutDetailConstants.valueColumnWidth, alignment: .trailing)
            Text(WorkoutDetailConstants.blocksHeaderHeartRate)
                .frame(width: WorkoutDetailConstants.heartRateColumnWidth, alignment: .trailing)
            if showsTarget {
                Color.clear.frame(width: WorkoutDetailConstants.dotColumnWidth, height: 1)
            }
        }
        .font(.caption2)
        .foregroundStyle(BrandColors.dim)
    }

    private func line(_ block: WorkoutBlock, bar: BlockBar?, indent: CGFloat, noun: BlockName? = nil, title: String? = nil) -> some View {
        let isRecovery = indent == 0 && block.kind == .recovery
        let isStride = StridesSummaryBuilder.isStride(block)
        let status = StridesSummaryBuilder.status(block)
        return HStack(spacing: 8) {
            label(block, indent: indent, noun: noun, title: title)
                .padding(.leading, indent)
                .frame(width: WorkoutDetailConstants.labelColumnWidth, alignment: .leading)
            if isStride {
                BlockBarView(bar: bar, color: BrandColors.accentFill)
            } else {
                BlockBarView(bar: bar, color: BrandColors.zone(block.dominantZone), striped: BrandColors.zoneStriped(block.dominantZone))
            }
            Text(isRecovery ? WorkoutListModel.clockText(block.seconds) : bar?.valueText ?? "—")
                .font(BrandFonts.number(indent > 0 || isRecovery ? 14 : 15))
                .foregroundStyle(indent > 0 || isRecovery ? BrandColors.dim : BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: WorkoutDetailConstants.valueColumnWidth, alignment: .trailing)
            (isStride ? Text("") : heartRateText(block))
                .font(BrandFonts.number(indent > 0 ? 12 : 13))
                .foregroundStyle(BrandColors.dim)
                .lineLimit(1)
                .frame(width: WorkoutDetailConstants.heartRateColumnWidth, alignment: .trailing)
            if showsTarget {
                Text(statusMark(status))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(statusColor(status))
                    .frame(width: WorkoutDetailConstants.dotColumnWidth)
            }
        }
    }

    private func heartRateText(_ block: WorkoutBlock) -> Text {
        guard let heartRate = block.avgHeartRate else { return Text(WorkoutDetailConstants.missingValue) }
        guard let zone = block.dominantZone else { return Text(String(format: WorkoutDetailConstants.heartRateFormat, heartRate)) }
        return Text("\(heartRate) ") + Text(ZoneText.short(zone)).fontWeight(.bold).foregroundStyle(BrandColors.dim)
    }

    @ViewBuilder
    private func label(_ block: WorkoutBlock, indent: CGFloat, noun: BlockName?, title: String?) -> some View {
        if indent > 0 {
            Text(title ?? shortLabel(block.label))
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        } else {
            let name = BlockNaming.tableLabel(block, noun: noun)
            let isRecovery = block.kind == .recovery
            VStack(alignment: .leading, spacing: 1) {
                Text(name.title)
                    .font(isRecovery ? .caption : .footnote)
                    .foregroundStyle(isRecovery ? BrandColors.dim : BrandColors.text.opacity(0.85))
                if let detail = name.detail {
                    Text(detail)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(BrandColors.dim)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    private func details(_ block: WorkoutBlock) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if showsTarget, let step = block.prescribed {
                Text("Prescrito: \(prescription(step))")
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
            }
            ForEach(Array(block.laps.enumerated()), id: \.offset) { index, lap in
                HStack {
                    Text("\(index + 1)")
                        .foregroundStyle(BrandColors.dim)
                        .frame(width: 22, alignment: .leading)
                    Text(distance(lap.distance))
                    Spacer()
                    Text(WorkoutListModel.paceText(metersPerSecond: lap.avgSpeed ?? (lap.timerSeconds > 0 ? lap.distance / lap.timerSeconds : nil)) ?? "—")
                    Text(lap.avgHeartRate.map { "\($0) bpm" } ?? "—")
                        .frame(width: 64, alignment: .trailing)
                }
                .font(BrandFonts.number(14))
                .foregroundStyle(BrandColors.text)
            }
        }
        .padding(.leading, 4)
    }

    private var hasFlat: Bool {
        kilometerBars.values.contains { $0.contains { $0.flat != nil } }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                if showsTarget {
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 3)
                            .strokeBorder(BrandColors.band, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                            .frame(width: 14, height: 8)
                        Text(WorkoutDetailConstants.legendTarget)
                    }
                }
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(BrandColors.text)
                        .frame(width: 14, height: 8)
                    Text(WorkoutDetailConstants.legendActual)
                }
            }
            if hasFlat {
                HStack(spacing: 5) {
                    Capsule()
                        .strokeBorder(BrandColors.text, lineWidth: 1.5)
                        .frame(width: 14, height: 10)
                    Text(WorkoutDetailConstants.legendFlat)
                }
            }
        }
        .font(.caption2)
        .foregroundStyle(BrandColors.dim)
    }

    private func shortLabel(_ label: String) -> String {
        for (long, short) in WorkoutDetailConstants.shortLabels where label.hasPrefix(long) {
            return label.replacingOccurrences(of: long, with: short)
        }
        return label
    }

    private func statusColor(_ status: BlockStatus) -> Color {
        switch status {
        case .inTarget: BrandColors.ready
        case .faster, .slower, .aboveTarget, .belowTarget, .incomplete: BrandColors.attentionText
        case .noTarget, .notExecuted: BrandColors.dim
        }
    }

    private func statusMark(_ status: BlockStatus) -> String {
        switch status {
        case .inTarget: DSStateTone.good.mark
        case .faster, .slower, .aboveTarget, .belowTarget, .incomplete: DSStateTone.attention.mark
        case .noTarget, .notExecuted: DSStateTone.neutral.mark
        }
    }

    private func prescription(_ step: PrescribedStep) -> String {
        let duration: String? = switch step.duration {
        case let .distance(meters): distance(meters)
        case let .time(seconds): WorkoutListModel.clockText(seconds)
        case .open, .repeatSteps: nil
        }
        let target: String? = switch step.target {
        case let .speed(low, high):
            range(
                low: WorkoutListModel.paceClock(metersPerSecond: high),
                high: WorkoutListModel.paceClock(metersPerSecond: low)
            ).map { "\($0) \(WorkoutConstants.paceUnit)" }
        case let .heartRateBpm(low, high): range(low: bound(low), high: bound(high)).map { "\($0) bpm" }
        case let .heartRatePercentMax(low, high): range(low: bound(low), high: bound(high)).map { "\($0)% da FC máx" }
        case let .heartRateZone(number): "Z\(number)"
        case .open: nil
        }
        return [duration, target].compactMap { $0 }.joined(separator: " · ").ifEmpty("livre")
    }

    private func bound(_ value: Int) -> String? {
        value > 0 ? "\(value)" : nil
    }

    private func range(low: String?, high: String?) -> String? {
        switch (low, high) {
        case let (low?, high?): "\(low)–\(high)"
        case let (low?, nil): "a partir de \(low)"
        case let (nil, high?): "até \(high)"
        case (nil, nil): nil
        }
    }

    private func distance(_ meters: Double) -> String {
        WorkoutFormat.blockDistance(meters)
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
