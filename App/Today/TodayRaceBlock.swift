import Insights
import LoopCore
import SwiftUI
import WorkoutAnalysis

struct TodayRaceBlock: View {
    let race: TargetRaceSummary
    let today: Day
    let onSetGoal: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            NavigationLink(value: TodayRoute.race(race.id)) { countdown }
                .buttonStyle(.cardLink)
            Rectangle().fill(BrandColors.line).frame(height: 1)
            if let goal = race.goal {
                NavigationLink(value: TodayRoute.race(race.id)) { GoalStandingRow(standing: goal, day: today, showsCountdown: false) }
                    .buttonStyle(.cardLink)
            } else {
                Button(action: onSetGoal) { withoutGoal }
                    .buttonStyle(.cardLink)
                    .accessibilityLabel(String(format: RacesConstants.setGoalFormat, race.name))
                    .accessibilityValue(RacesText.todayText(race.predictionSeconds))
            }
        }
    }

    private var countdown: some View {
        let number = RaceCountdownText.number(today: today, race: race.day)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: DSSpacing.s2))
        return VStack(alignment: .leading, spacing: DSSpacing.s1) {
            DSSectionHeader(title: SidebarConstants.raceTitle, trailing: RacesText.dayText(race.day, today: today), showsChevron: true)
            layout {
                SidebarNumber(value: number.value, unit: number.unit)
                if !typeSize.isAccessibilitySize { Spacer(minLength: DSSpacing.s2) }
                if let days = RaceCountdownText.days(today: today, race: race.day) {
                    Text(days).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var withoutGoal: some View {
        VStack(alignment: .leading, spacing: DSSpacing.tight) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(RacesText.distanceText(race.meters)).foregroundStyle(BrandColors.text)
                Spacer(minLength: DSSpacing.s2)
                Text(RacesConstants.setGoal).foregroundStyle(BrandColors.accent)
            }
            .font(.subheadline.weight(.semibold))
            Text(RacesText.todayText(race.predictionSeconds)).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}
