import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import WorkoutAnalysis

struct SidebarGoalCards: View {
    @Environment(AppModel.self) private var model
    @Query private var races: [RaceRecord]
    @Query private var goals: [GoalRecord]
    @State private var shown = RaceGoalsLoader.last

    var body: some View {
        let today = Day.today()
        VStack(alignment: .leading, spacing: SidebarConstants.cardSpacing) {
            if let race = shown?.race { SidebarRaceCard(race: race, today: today) }
            if let others = shown?.others, !others.isEmpty { SidebarGoalsCard(goals: others, today: today) }
        }
        .task(id: RaceGoalsToken(day: today, data: model.dataToken, edits: races.map(\.updatedAt) + goals.map(\.updatedAt))) {
            let loaded = await RaceGoalsLoader.load(container: model.container, today: today)
            guard !Task.isCancelled else { return }
            shown = loaded
        }
    }
}

struct SidebarRaceCard: View {
    let race: TargetRaceSummary
    let today: Day

    private typealias C = SidebarConstants

    var body: some View {
        let number = RaceCountdownText.number(today: today, race: race.day)
        SidebarCard {
            DSSectionHeader(title: C.raceTitle, trailing: String(format: C.raceDateFormat, race.day.day, TodayConstants.months[race.day.month - 1]))
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                SidebarNumber(value: number.value, unit: number.unit)
                Spacer(minLength: DSSpacing.s2)
                if let days = RaceCountdownText.days(today: today, race: race.day) {
                    Text(days).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(race.name).lineLimit(2)
                Spacer(minLength: DSSpacing.s2)
                Text(String(format: C.raceDistanceFormat, GoalsText.kilometers(race.meters / WorkoutConstants.metersPerKilometer)))
                    .fixedSize()
            }
            .font(.footnote)
            .foregroundStyle(BrandColors.dim)
            if let goal = race.goal, let target = goal.targetSeconds {
                GoalStandingRow(standing: goal, day: today, title: WorkoutFormat.clock(target), showsCountdown: false)
                    .padding(.top, C.goalTop)
            }
        }
    }
}

struct SidebarGoalsCard: View {
    let goals: [GoalStanding]
    let today: Day

    var body: some View {
        SidebarCard {
            DSSectionTitle(TodayConstants.goalsTitle)
            ForEach(goals) { goal in
                if goal.id != goals.first?.id {
                    Rectangle().fill(BrandColors.line).frame(height: 1).padding(.vertical, DSSpacing.tight)
                }
                GoalStandingRow(standing: goal, day: today).padding(.top, goal.id == goals.first?.id ? DSSpacing.s1 : 0)
            }
        }
    }
}

struct SidebarNumber: View {
    let value: String
    let unit: String

    private typealias C = TodayConstants

    var body: some View {
        Text(value).font(BrandFonts.number(C.weekNumberSize)).foregroundStyle(BrandColors.text)
            + Text(unit).font(BrandFonts.number(C.weekUnitSize)).foregroundStyle(BrandColors.dim)
    }
}
