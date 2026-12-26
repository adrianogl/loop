import GarminAPI
import SwiftUI

struct RaceDayCard: View {
    let model: NextRaceModel
    let info: RaceInfo
    let client: GarminAccountClient?

    var body: some View {
        VStack(alignment: .leading, spacing: DSLaneConstants.groupTop) {
            if !model.isStale, PageSource.eveDay(info, at: .now) != nil {
                TimelineView(.everyMinute) { timeline in
                    if let day = PageSource.eveDay(info, at: timeline.date) { EveTextView(input: eve, day: day) }
                }
            }
            PaceStrategyCard(model: model)
            RaceCoursePointsCard(raceId: info.id, distance: info.distance, targetSeconds: model.target?.seconds ?? info.goalSeconds, weather: model.weather)
            RaceStrategyUploadButton(info: info, strategy: model.strategy, client: client)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var eve: EvePageInput {
        EvePageInput(
            info: info, strategy: model.strategy, hasCourse: model.profile != nil, prediction: model.outlook.today, weeks: model.weeks, target: model.target, today: model.today
        )
    }
}
