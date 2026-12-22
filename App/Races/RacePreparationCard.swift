import SwiftUI

struct RacePreparationCard: View {
    let model: NextRaceModel
    let onChat: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSLaneConstants.groupTop) {
            RaceChecklistCard(items: model.checklist, blockStart: model.blockStart.map { RacesText.dayText($0, today: model.today) })
            if let start = model.blockStart {
                RaceBlockCard(weeks: model.weeks, blockStart: start, today: model.today, reading: model.blockReading, longest: model.weeklyLongest)
            }
            if let taper = model.taper {
                RaceTaperCard(plan: taper)
            }
            AskIntelligenceLink(title: WorkoutChatConstants.askRace, action: onChat)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
