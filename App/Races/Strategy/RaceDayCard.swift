import GarminAPI
import SwiftUI

struct RaceDayCard: View {
    let model: NextRaceModel
    let info: RaceInfo
    let client: GarminAccountClient?

    var body: some View {
        VStack(alignment: .leading, spacing: DSLaneConstants.groupTop) {
            PaceStrategyCard(model: model)
            RaceCoursePointsCard(raceId: info.id, distance: info.distance, targetSeconds: model.target?.seconds ?? info.goalSeconds, weather: model.weather)
            RaceStrategyUploadButton(info: info, strategy: model.strategy, client: client)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
