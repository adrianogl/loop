import Foundation
import LoopCore

enum RaceTargetBuilder {
    static func target(_ info: RaceInfo, prediction: Double?, today: Day) -> RaceTargetData {
        RaceTargetData(
            id: info.id,
            name: info.name,
            dateText: RacesText.dayText(info.day, today: today),
            distanceText: RacesText.distanceText(info.distance),
            days: max(today.days(until: info.day), 0),
            weeks: today.calendarWeeks(until: info.day),
            predictionSeconds: prediction,
            goalSeconds: info.goalSeconds,
            gapText: RacesText.goalGapText(prediction: prediction, goal: info.goalSeconds),
            remainingText: RacesText.remainingText(prediction: prediction, goal: info.goalSeconds)
        )
    }
}
