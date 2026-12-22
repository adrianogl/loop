import Foundation
import LoopCore

enum RaceTargetBuilder {
    static func target(_ info: RaceInfo, prediction: Double?, today: Day) -> RaceTargetData {
        return RaceTargetData(
            id: info.id,
            name: info.name,
            dateText: RacesText.shortDate(info.day),
            distanceText: RacesText.distanceText(info.distance),
            days: max(today.days(until: info.day), 0),
            predictionSeconds: prediction,
            goalSeconds: info.goalSeconds,
            gapText: RacesText.goalGapText(prediction: prediction, goal: info.goalSeconds)
        )
    }
}
