import FITReader
import SwiftUI
import WorkoutAnalysis

struct BlocksSection: View {
    let blocks: [WorkoutBlock]
    let bars: [BlockBar]
    let kilometers: [Int: [WorkoutBlock]]
    let showsTarget: Bool
    var workoutName: String? = nil
    @State private var expanded: Set<Int> = []

    private typealias C = WorkoutDetailConstants

    var body: some View {
        let noun = BlockNaming.workoutNoun(blocks, workoutName: workoutName)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(BlockNaming.sections(blocks, noun: noun).enumerated()), id: \.offset) { _, section in
                if section.stridesAtEnd, let summary = StridesSummaryBuilder.summary(section.positions, blocks: blocks, hills: TrainerHillsText.isHillRun(workoutName)) {
                    stridesRows(summary)
                } else {
                    blockRows(section.positions, noun: noun)
                }
            }
            legend.padding(.top, DSSpacing.s2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func blockRows(_ positions: [Int], noun: BlockName?) -> some View {
        ForEach(Array(positions.enumerated()), id: \.element) { index, position in
            let block = blocks[position]
            if block.kind == .recovery {
                recoveryRow(block)
            } else {
                row(position: position, noun: noun, target: showsTarget ? BlockNaming.targetLabel(positions, index: index, blocks: blocks) : nil)
            }
            let rows = kilometers[position] ?? []
            ForEach(Array(rows.enumerated()), id: \.offset) { kmIndex, kilometer in
                VStack(alignment: .leading, spacing: 2) {
                    subRow(kilometer, title: (BlockNaming.kilometerLabel(rows, index: kmIndex) ?? kilometer.label).lowercased(), value: WorkoutListModel.paceClock(metersPerSecond: kilometer.avgSpeed))
                    if let elevation = KilometerElevationBuilder.elevation(kilometer) { elevationLine(elevation) }
                    if let wind = KilometerWindBuilder.wind(kilometer) { windLine(wind) }
                }
                .padding(.leading, C.kilometerIndent)
                .padding(.bottom, DSSpacing.s2)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func row(position: Int, noun: BlockName?, target: String?) -> some View {
        let block = blocks[position]
        let canExpand = blocks.count > 1 && block.laps.count > 1 && (kilometers[position] ?? []).isEmpty
        let name = BlockNaming.rowTitle(block, noun: noun)
        return VStack(alignment: .leading, spacing: DSSpacing.tight) {
            line(
                title: name, detail: target, bar: bars.indices.contains(position) ? bars[position] : nil,
                value: WorkoutListModel.paceClock(metersPerSecond: block.avgSpeed), valueDetail: StridesSummaryBuilder.isStride(block) ? nil : heartRate(block),
                status: StridesSummaryBuilder.status(block), expanded: canExpand ? expanded.contains(position) : nil
            )
            if block.prescribed == nil, let wind = KilometerWindBuilder.wind(block) { windLine(wind) }
            if expanded.contains(position) { details(block) }
        }
        .padding(.vertical, C.rowPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .opacity(block.status == .notExecuted ? C.notExecutedOpacity : 1)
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

    private func line(title: String, detail: String?, bar: BlockBar?, value: String?, valueDetail: String?, status: BlockStatus, expanded: Bool? = nil) -> some View {
        HStack(spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                if let detail { Text(detail).font(.caption.monospacedDigit()).foregroundStyle(BrandColors.dim) }
            }
            .lineLimit(1)
            .minimumScaleFactor(C.labelScale)
            .frame(width: C.labelColumnWidth, alignment: .leading)
            BlockBarView(bar: bar)
            VStack(alignment: .trailing, spacing: 0) {
                Text(value ?? C.missingValue).font(BrandFonts.number(C.blockValueSize)).foregroundStyle(BrandColors.text)
                if let valueDetail { Text(valueDetail).font(.caption.monospacedDigit()).foregroundStyle(BrandColors.dim) }
            }
            .lineLimit(1)
            .minimumScaleFactor(C.labelScale)
            .frame(width: C.valueColumnWidth, alignment: .trailing)
            if showsTarget || expanded != nil {
                VStack(spacing: DSSpacing.s1) {
                    if showsTarget { Text(statusMark(status)).font(.subheadline.weight(.bold)).foregroundStyle(statusColor(status)) }
                    if let expanded { CardDisclosure(expanded: expanded) }
                }
                .frame(width: C.dotColumnWidth)
            }
        }
    }

    private func recoveryRow(_ block: WorkoutBlock) -> some View {
        subRow(block, title: BlockNaming.rowTitle(block), value: WorkoutListModel.clockText(block.seconds))
            .padding(.leading, C.kilometerIndent)
            .padding(.bottom, DSSpacing.s3)
            .opacity(block.status == .notExecuted ? C.notExecutedOpacity : 1)
            .accessibilityElement(children: .combine)
    }

    private func subRow(_ block: WorkoutBlock, title: String, value: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s4) {
            Text(title)
            Spacer(minLength: 0)
            Text(value ?? C.missingValue)
            if let heartRate = heartRate(block) { Text(heartRate) }
        }
        .font(.subheadline)
        .monospacedDigit()
        .foregroundStyle(BrandColors.dim)
        .lineLimit(1)
        .minimumScaleFactor(C.labelScale)
    }

    private func heartRate(_ block: WorkoutBlock) -> String? {
        guard let heartRate = block.avgHeartRate else { return nil }
        let text = String(format: C.blockHeartRateFormat, heartRate)
        return block.dominantZone.map { "\(text) \(ZoneText.short($0))" } ?? text
    }

    private func stridesRows(_ summary: StridesSummary) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            line(title: summary.title, detail: summary.target, bar: summary.bar, value: summary.paceText, valueDetail: StridesSummaryConstants.averageLabel, status: summary.status)
            HStack(spacing: C.stridePaceSpacing) {
                ForEach(Array(summary.paces.enumerated()), id: \.offset) { _, pace in
                    VStack(spacing: 1) {
                        Text(pace.pace).font(BrandFonts.number(C.stridePaceSize)).foregroundStyle(BrandColors.text)
                        Text(pace.ordinal).font(.caption2).foregroundStyle(BrandColors.dim)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(C.labelScale)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DSSpacing.tight)
                    .background(BrandColors.track, in: RoundedRectangle(cornerRadius: DSRadius.small))
                }
            }
            Text(summary.note).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, C.rowPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    private func elevationLine(_ elevation: KilometerElevation) -> some View {
        HStack(spacing: DSSpacing.s2) {
            Text(String(format: C.climbFormat, elevation.climb)).fontWeight(.semibold).foregroundStyle(BrandColors.text)
            Text(String(format: C.descentFormat, elevation.descent)).fontWeight(.semibold).foregroundStyle(BrandColors.dim)
            Text(C.flatPaceLabel).foregroundStyle(BrandColors.dim)
                + Text(" " + elevation.flatPace).fontWeight(.semibold).foregroundStyle(BrandColors.text)
        }
        .font(.caption.monospacedDigit())
    }

    private func windLine(_ wind: KilometerWind) -> some View {
        HStack(spacing: DSSpacing.tight) {
            Image(systemName: wind.headwind ? C.headwindSymbol : C.tailwindSymbol)
                .foregroundStyle(wind.headwind ? BrandColors.attentionText : BrandColors.dim)
            Text("\(wind.headwind ? C.headwindLabel : C.tailwindLabel), \(wind.speedText)").foregroundStyle(BrandColors.dim)
            Text(wind.calmPace + " " + C.calmPaceLabel).fontWeight(.semibold).foregroundStyle(BrandColors.text)
        }
        .font(.caption.monospacedDigit())
        .accessibilityElement(children: .combine)
    }

    private func details(_ block: WorkoutBlock) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            ForEach(Array(block.laps.enumerated()), id: \.offset) { index, lap in
                HStack {
                    Text("\(index + 1)").foregroundStyle(BrandColors.dim).frame(width: C.lapIndexWidth, alignment: .leading)
                    Text(WorkoutFormat.blockDistance(lap.distance))
                    Spacer()
                    Text(WorkoutListModel.paceText(metersPerSecond: lap.avgSpeed ?? (lap.timerSeconds > 0 ? lap.distance / lap.timerSeconds : nil)) ?? C.missingValue)
                    Text(lap.avgHeartRate.map { String(format: C.heartRateFormat, $0) } ?? C.missingValue).frame(width: C.lapHeartRateWidth, alignment: .trailing)
                }
                .font(BrandFonts.number(C.kilometerValueSize))
                .foregroundStyle(BrandColors.text)
            }
        }
        .padding(.leading, DSSpacing.s1)
    }

    private var legend: some View {
        HStack(spacing: DSSpacing.s4) {
            if showsTarget {
                item(C.legendTarget) { Capsule().fill(BrandColors.accentFill.opacity(C.bandOpacity)) }
            }
            item(C.legendActual) { Rectangle().fill(BrandColors.text).frame(width: C.markWidth) }
            if bars.contains(where: { $0.flat != nil }) {
                item(C.legendFlat) { Capsule().strokeBorder(BrandColors.text, lineWidth: C.flatLineWidth).frame(width: C.flatMarkWidth) }
            }
        }
        .font(.caption)
        .foregroundStyle(BrandColors.dim)
    }

    private func item(_ text: String, @ViewBuilder swatch: () -> some View) -> some View {
        HStack(spacing: DSSpacing.s1) {
            swatch().frame(width: C.legendSwatch, height: C.barHeight)
            Text(text)
        }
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
}
