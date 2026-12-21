import GarminAPI
import SwiftUI

struct RaceDayCard: View {
    let model: NextRaceModel
    let info: RaceInfo
    let client: GarminAccountClient?

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            DSSectionTitle(RacesConstants.raceDayStrategyTitle)
            PaceStrategyCard(model: model)
            RaceCoursePointsCard(raceId: info.id, distance: info.distance, profile: model.profile, targetSeconds: model.target?.seconds ?? info.goalSeconds)
            RaceStrategyUploadButton(info: info, strategy: model.strategy, client: client)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DSLaneConstants.groupTop)
    }
}
