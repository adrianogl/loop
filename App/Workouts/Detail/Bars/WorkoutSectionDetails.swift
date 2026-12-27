import SwiftUI
import WorkoutAnalysis

struct WorkoutSectionDetails: View {
    let section: WorkoutSection
    let note: String?

    private typealias C = WorkoutDetailConstants

    var body: some View {
        VStack(alignment: .leading, spacing: WorkoutSectionConstants.detailSpacing) {
            ForEach(section.bars) { bar in
                VStack(alignment: .leading, spacing: 2) {
                    WorkoutDetailLine(title: WorkoutSectionText.title(bar), value: WorkoutSectionText.value(bar), heartRate: WorkoutSectionText.heartRate(bar.block), isPause: bar.isPause)
                    WorkoutConditionLines(block: bar.block)
                    WorkoutLapRows(bar: bar)
                }
                .padding(.leading, bar.isPause ? C.kilometerIndent : 0)
                .accessibilityElement(children: .combine)
            }
            if let note {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct WorkoutDetailLine: View {
    let title: String
    let value: String
    let heartRate: String?
    let isPause: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s4) {
            Text(title)
            Spacer(minLength: 0)
            Text(value).foregroundStyle(isPause ? BrandColors.dim : BrandColors.text)
            if let heartRate { Text(heartRate) }
        }
        .font(.subheadline)
        .monospacedDigit()
        .foregroundStyle(BrandColors.dim)
        .lineLimit(1)
        .minimumScaleFactor(WorkoutDetailConstants.labelScale)
    }
}

struct WorkoutLapRows: View {
    let bar: WorkoutBar

    private typealias C = WorkoutDetailConstants

    var body: some View {
        if bar.kilometers.count > 1 {
            ForEach(Array(bar.kilometers.enumerated()), id: \.offset) { index, kilometer in
                VStack(alignment: .leading, spacing: 2) {
                    WorkoutDetailLine(
                        title: (BlockNaming.kilometerLabel(bar.kilometers, index: index) ?? kilometer.label).lowercased(),
                        value: WorkoutListModel.paceClock(metersPerSecond: kilometer.avgSpeed) ?? C.missingValue, heartRate: WorkoutSectionText.heartRate(kilometer), isPause: true
                    )
                    WorkoutConditionLines(block: kilometer)
                }
                .padding(.leading, C.kilometerIndent)
            }
        } else if bar.block.laps.count > 1, !bar.isPause {
            ForEach(Array(bar.block.laps.enumerated()), id: \.offset) { index, lap in
                HStack {
                    Text("\(index + 1)").foregroundStyle(BrandColors.dim).frame(width: C.lapIndexWidth, alignment: .leading)
                    Text(WorkoutFormat.blockDistance(lap.distance))
                    Spacer()
                    Text(WorkoutListModel.paceText(metersPerSecond: lap.avgSpeed ?? (lap.timerSeconds > 0 ? lap.distance / lap.timerSeconds : nil)) ?? C.missingValue)
                    Text(lap.avgHeartRate.map { String(format: C.heartRateFormat, $0) } ?? C.missingValue).frame(width: C.lapHeartRateWidth, alignment: .trailing)
                }
                .font(BrandFonts.number(C.kilometerValueSize))
                .foregroundStyle(BrandColors.text)
                .padding(.leading, C.kilometerIndent)
            }
        }
    }
}

struct WorkoutConditionLines: View {
    let block: WorkoutBlock

    private typealias C = WorkoutDetailConstants

    var body: some View {
        if let elevation = KilometerElevationBuilder.elevation(block) { elevationLine(elevation) }
        if let wind = KilometerWindBuilder.wind(block) { windLine(wind) }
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
}
