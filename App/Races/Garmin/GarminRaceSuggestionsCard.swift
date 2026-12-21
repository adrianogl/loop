import GarminAPI
import SwiftUI

struct GarminRaceSuggestionsCard: View {
    private typealias C = GarminRaceConstants
    let state: GarminRaceSuggestions
    let onAdd: (GarminRaceEvent) -> Void
    let onIgnore: (GarminRaceEvent) -> Void
    let onApply: (GarminRaceChange) -> Void
    let onKeep: (GarminRaceChange) -> Void

    var body: some View {
        if !state.suggestions.isEmpty {
            DSLane(title: state.suggestions.count == 1 ? C.suggestionTitleOne : String(format: C.suggestionTitleFormat, state.suggestions.count)) {
                DSChip(text: GarminComparisonConstants.name)
            }
            ForEach(state.suggestions) { event in
                RaceDecisionLane(
                    title: event.name, detail: [GarminRaceSuggestionBuilder.meta(event), event.courseId == nil ? C.noCourse : nil].compactMap { $0 }.joined(separator: C.separator),
                    primary: C.add, onPrimary: { onAdd(event) }, secondary: C.ignore, onSecondary: { onIgnore(event) }
                )
            }
        }
        ForEach(state.changes) { change in
            RaceDecisionLane(
                title: change.raceName, detail: change.lines.joined(separator: C.separator),
                primary: C.apply, onPrimary: { onApply(change) }, secondary: C.keep, onSecondary: { onKeep(change) }
            )
        }
    }
}

struct RaceDecisionLane: View {
    let title: String
    let detail: String
    let primary: String
    let onPrimary: () -> Void
    let secondary: String
    let onSecondary: () -> Void

    var body: some View {
        DSLane(title: title, detail: detail) {
            HStack(spacing: DSSpacing.s1) {
                Button(primary, action: onPrimary)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
                    .frame(minHeight: DSButtonConstants.height)
                Text(RacesConstants.captionSeparator).foregroundStyle(BrandColors.dim)
                Button(secondary, action: onSecondary)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.dim)
                    .frame(minHeight: DSButtonConstants.height)
            }
            .buttonStyle(.plain)
        }
        .accessibilityElement(children: .contain)
    }
}
