import Insights
import SwiftUI

struct EvolutionForecastView: View {
    let distances: [EvolutionDistance]
    let period: MetricPeriod
    @State private var selectedMeters: Double?
    @State private var selectedEvent: EvolutionForecastSelection?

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
                    EvolutionForecastChart(distance: selected, eventIndex: eventIndex(selected)) { index in
                        selectedEvent = EvolutionForecastSelection(meters: selected.meters, day: selected.events[index].day)
                    }
                    if let index = eventIndex(selected) { EvolutionForecastEventRow(event: selected.events[index]) }
                }
            }
        }
    }

    private func eventIndex(_ distance: EvolutionDistance) -> Int? {
        let chosen = selectedEvent.flatMap { selection in
            selection.meters == distance.meters ? distance.events.firstIndex { $0.day == selection.day } : nil
        }
        return chosen ?? distance.events.indices.last
    }

    private func cards(_ selected: EvolutionDistance) -> some View {
        VStack(spacing: DSSpacing.s3) {
            ForEach(rows, id: \.first?.id) { row in
                HStack(spacing: DSSpacing.s3) {
                    ForEach(row) { distance in
                        EvolutionForecastCard(distance: distance, isSelected: distance.id == selected.id) {
                            selectedMeters = distance.meters
                            selectedEvent = nil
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
