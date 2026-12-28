import LoopCore
import Storage
import SwiftData
import SwiftUI

struct TodayGoalsSection: View {
    let initial: RaceGoals
    let today: Day
    @Environment(AppModel.self) private var app
    @Query private var races: [RaceRecord]
    @Query private var goals: [GoalRecord]
    @State private var loaded: RaceGoals?
    @State private var loadedDay: Day?
    @State private var editedRace: TodayRaceEdit?

    var body: some View {
        let shown = loadedDay == today ? loaded ?? initial : initial
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if let race = shown.race {
                TodayRaceBlock(race: race, today: today) { editedRace = TodayRaceEdit(id: race.id) }
                    .padding(.top, TodayConstants.sectionTopPadding)
            }
            if !shown.others.isEmpty {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    DSSectionTitle(TodayConstants.goalsTitle)
                    ForEach(shown.others) { goal in
                        Rectangle().fill(BrandColors.line).frame(height: 1)
                        GoalStandingRow(standing: goal, day: today)
                    }
                }
                .padding(.top, TodayConstants.sectionTopPadding)
            }
        }
        .dsModal(item: $editedRace) { RaceEditorSheet(raceId: $0.id) }
        .task(id: RaceGoalsToken(day: today, data: app.dataToken, edits: races.map(\.updatedAt) + goals.map(\.updatedAt))) {
            let next = await RaceGoalsLoader.load(container: app.container, today: today)
            guard !Task.isCancelled else { return }
            loaded = next
            loadedDay = today
        }
    }
}
