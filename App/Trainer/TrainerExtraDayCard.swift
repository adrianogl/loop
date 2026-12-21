import Insights
import SwiftUI

struct TrainerExtraDayCard: View {
    let suggestion: TrainerExtraDay
    let currentRuns: Int
    let keep: () -> Void
    let review: () -> Void
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Button { expanded.toggle() } label: {
                DSLane(title: TrainerDaysText.extraDayTitle) {
                    HStack(spacing: DSSpacing.s1) {
                        Text(TrainerDaysText.extraDayChange(currentRuns, suggestion.preference.runs)).font(.caption).foregroundStyle(BrandColors.dim)
                        CardDisclosure(expanded: expanded)
                    }
                }
            }
            .buttonStyle(.cardLink)
            if expanded {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    Text(TrainerDaysText.extraDayReason(suggestion)).font(.footnote).foregroundStyle(BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                    DSLaneGroup {
                        DSLane(title: TrainerDaysText.extraDayEasyTitle, value: TrainerDaysText.extraDayPair(suggestion.currentEasyMeters, suggestion.nextEasyMeters), style: .text)
                        DSLane(title: TrainerDaysText.extraDayLongTitle, value: TrainerDaysText.extraDayPair(suggestion.currentLongMeters, suggestion.nextLongMeters), style: .text)
                        DSLane(title: TrainerDaysText.extraDayWeekTitle, value: TrainerDaysText.extraDayPair(suggestion.currentWeekMeters, suggestion.nextWeekMeters), style: .text)
                    }
                    Text(TrainerDaysText.extraDayHint(suggestion)).font(.caption).foregroundStyle(BrandColors.dim)
                    HStack {
                        Button(TrainerDaysText.extraDayKeep(currentRuns), action: keep).buttonStyle(.ds(.text))
                        Spacer(minLength: DSSpacing.s3)
                        Button(TrainerDaysText.extraDayReview(suggestion.preference.runs), action: review).buttonStyle(.ds(.text))
                    }
                }
            }
        }
    }
}
