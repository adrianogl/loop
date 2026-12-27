import SwiftUI

struct EvolutionForecastCard: View {
    let distance: EvolutionDistance
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title) private var numberScale = 1.0

    private typealias C = EvolutionForecastConstants
    private typealias T = EvolutionForecastText

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                heading
                figures
                change
                if !distance.isRace {
                    record
                    if let target = distance.target {
                        Text(T.goal(today: distance.today, target: target)).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                }
                Spacer(minLength: 0)
                EvolutionForecastSparkline(distance: distance)
            }
            .padding(BrandConstants.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(BrandColors.card, in: shape)
            .overlay(shape.strokeBorder(isSelected ? BrandColors.accentFill : BrandColors.cardBorder, lineWidth: isSelected ? C.selectedBorderWidth : C.borderWidth))
            .contentShape(shape)
        }
        .buttonStyle(.cardLink)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var stacked: Bool { typeSize.isAccessibilitySize }

    private var heading: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: DSSpacing.s2))
        return layout {
            HStack(spacing: DSSpacing.s1) {
                if distance.isRace { Image(systemName: EvolutionSummaryConstants.raceSymbol).font(.caption2).accessibilityHidden(true) }
                Text(distance.label)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(BrandColors.text)
            if distance.isRace {
                if !stacked { Spacer(minLength: 0) }
                Text(distance.caption).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
    }

    private var figures: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: DSSpacing.s2))
        return layout {
            number(distance.today, size: distance.isRace ? C.raceTimeSize : C.timeSize)
            if distance.isRace, let target = distance.target {
                if !stacked { Spacer(minLength: 0) }
                VStack(alignment: stacked ? .leading : .trailing, spacing: 0) {
                    Text(String(format: EvolutionSummaryConstants.targetFormat, WorkoutListModel.clockText(target)))
                        .font(BrandFonts.number(C.targetSize * numberScale))
                        .foregroundStyle(BrandColors.text)
                    Text(EvolutionSummaryText.remaining(today: distance.today, target: target)).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
        }
    }

    @ViewBuilder
    private var change: some View {
        if let change = EvolutionSummaryText.predictionChange(distance.change, today: distance.today) {
            DSDelta(text: change.text, trend: change.trend)
        }
    }

    private var record: some View {
        let record = T.record(today: distance.today, record: distance.record)
        return Text(record.text)
            .font(.caption.weight(record.beats ? .semibold : .regular))
            .foregroundStyle(record.beats ? BrandColors.record : BrandColors.dim)
    }

    private func number(_ seconds: Double, size: CGFloat) -> some View {
        Text(WorkoutListModel.clockText(seconds))
            .font(BrandFonts.number(size * numberScale))
            .foregroundStyle(BrandColors.text)
            .lineLimit(1)
            .minimumScaleFactor(C.minimumScale)
    }
}
