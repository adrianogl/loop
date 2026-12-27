import Insights
import SwiftUI

struct EvolutionForecastView: View {
    let distances: [EvolutionDistance]
    let period: MetricPeriod
    @State private var selectedMeters: Double?
    @State private var selectedPoint: EvolutionForecastSelection?

    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = EvolutionForecastConstants

    private var selected: EvolutionDistance? {
        distances.first { $0.meters == selectedMeters } ?? EvolutionDistances.initial(distances)
    }

    private var rows: [[EvolutionDistance]] {
        EvolutionDistances.rows(distances, columns: typeSize.isAccessibilitySize ? 1 : C.columns)
    }

    var body: some View {
        if let selected {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                DSExplainedTitle(ExplanationConstants.forecastTitle, items: ExplanationConstants.forecast)
                cards(selected)
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    heading(selected)
                    EvolutionForecastChart(distance: selected, selectedIndex: selectedIndex(selected)) { index in
                        selectedPoint = EvolutionForecastSelection(meters: selected.meters, date: selected.points[index].date)
                    }
                }
            }
        }
    }

    private func selectedIndex(_ distance: EvolutionDistance) -> Int? {
        selectedPoint.flatMap { selection in
            selection.meters == distance.meters ? distance.points.firstIndex { $0.date == selection.date } : nil
        }
    }

    private func cards(_ selected: EvolutionDistance) -> some View {
        VStack(spacing: DSSpacing.s3) {
            ForEach(rows, id: \.first?.id) { row in
                HStack(spacing: DSSpacing.s3) {
                    ForEach(row) { distance in
                        EvolutionForecastCard(distance: distance, isSelected: distance.id == selected.id) {
                            selectedMeters = distance.meters
                            selectedPoint = nil
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func heading(_ distance: EvolutionDistance) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(distance.label).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            if !distance.isRace, distance.target != nil {
                Text(distance.caption).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Spacer(minLength: 0)
            Text(EvolutionSummaryConstants.changeCaptions[period] ?? "").font(.caption).foregroundStyle(BrandColors.dim)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
