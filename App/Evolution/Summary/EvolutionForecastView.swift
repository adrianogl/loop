import Insights
import SwiftUI
import WorkoutAnalysis

struct EvolutionForecastView: View {
    let distances: [EvolutionDistance]
    let period: MetricPeriod
    @State private var selectedMeters: Double?

    private typealias C = EvolutionSummaryConstants
    private typealias T = EvolutionSummaryText

    private var selected: EvolutionDistance? {
        distances.first { $0.meters == selectedMeters } ?? EvolutionDistances.initial(distances)
    }

    var body: some View {
        if let selected {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                chips(selected)
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    figures(selected)
                    EvolutionForecastChart(distance: selected)
                }
            }
        }
    }

    private func chips(_ selected: EvolutionDistance) -> some View {
        HStack(spacing: DSSpacing.tight) {
            ForEach(distances) { distance in
                let isSelected = distance.id == selected.id
                Button { selectedMeters = distance.meters } label: {
                    HStack(spacing: DSSpacing.s1) {
                        if distance.isRace { Image(systemName: C.raceSymbol).font(.caption2) }
                        Text(distance.label)
                    }
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(C.chipScale)
                    .foregroundStyle(isSelected ? BrandColors.chipSelectedText : BrandColors.dim)
                    .padding(.horizontal, C.chipPadding)
                    .frame(maxWidth: .infinity, minHeight: DSButtonConstants.textHeight)
                    .background(isSelected ? BrandColors.chipSelectedFill : .clear, in: Capsule())
                    .overlay(Capsule().strokeBorder(isSelected ? BrandColors.accentFill.opacity(DSFilterChipConstants.selectedBorderOpacity) : BrandColors.line))
                    .contentShape(Capsule())
                }
                .buttonStyle(.cardLink)
                .accessibilityLabel(distance.isRace ? String(format: C.raceChipFormat, distance.label) : distance.label)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func figures(_ distance: EvolutionDistance) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 0) {
                Text(distance.caption).font(.caption).foregroundStyle(BrandColors.dim)
                Text(WorkoutFormat.clock(distance.today))
                    .font(BrandFonts.number(C.heroSize))
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(1)
                    .minimumScaleFactor(C.chipScale)
            }
            Spacer(minLength: DSSpacing.s2)
            VStack(alignment: .trailing, spacing: 0) {
                if let target = distance.target {
                    Text(String(format: C.targetFormat, WorkoutFormat.clock(target)))
                        .font(BrandFonts.number(C.targetSize))
                        .foregroundStyle(BrandColors.text)
                    Text(T.remaining(today: distance.today, target: target))
                        .font(.caption)
                        .foregroundStyle(BrandColors.dim)
                } else if let change = T.predictionChange(distance.change) {
                    DSDelta(text: change.text, trend: change.trend, font: .subheadline.weight(.semibold))
                    Text(C.changeCaptions[period] ?? "").font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
