import Foundation
import Insights
import LoopCore

enum TrainerDifficultyText {
    private typealias C = TrainerDifficultyConstants

    static func bandName(_ score: Int) -> String {
        C.bandNames[TrainerDifficulty.band(score)] ?? ""
    }

    static func plannedCaption(_ score: Int) -> String {
        C.outOf + C.separator + bandName(score)
    }

    static func doneCaption(_ difficulty: TrainerWorkoutDifficulty) -> String? {
        if let done = difficulty.doneScore {
            let planned = difficulty.plannedScore.map { C.separator + C.plannedSuffix + " \($0)" } ?? ""
            return C.outOf + C.separator + bandName(done) + planned
        }
        guard let planned = difficulty.plannedScore else { return nil }
        return plannedCaption(planned) + C.separator + C.noHeartRate
    }

    static func zoneMinutes(_ load: TrainerLoad) -> String? {
        let parts = (1...load.zoneMinutes.count).compactMap { zone -> String? in
            let minutes = Int(load.minutes(in: zone).rounded())
            return minutes >= C.minimumZoneMinutes ? String(format: C.zoneMinutesFormat, minutes, zone) : nil
        }
        return parts.isEmpty ? nil : list(parts) + "."
    }

    static func workoutName(_ workout: TrainerWorkout) -> String {
        String(format: C.workoutNameFormat, C.articleNames[workout.kind] ?? "", TrainerText.kilometersNumber(workout.totalMeters))
    }

    static func comparison(_ difficulty: TrainerWorkoutDifficulty) -> String? {
        let heavier = difficulty.lighter.map { String(format: C.heavierFormat, workoutName($0.workout), $0.score) }
        switch (heavier, difficulty.heavier) {
        case let (heavier?, lighter?):
            return heavier + C.listSeparator + String(format: C.lighterFormat, workoutName(lighter.workout), lighter.score) + "."
        case let (heavier?, nil):
            return heavier + "."
        case let (nil, lighter?):
            return String(format: C.lighterOpeningFormat, workoutName(lighter.workout), lighter.score) + "."
        case (nil, nil):
            return nil
        }
    }

    static func plannedContext(_ difficulty: TrainerWorkoutDifficulty) -> String? {
        let second = difficulty.plannedScore == nil ? C.historyShort : comparison(difficulty)
        let parts = [zoneMinutes(difficulty.planned), second].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    static func reason(_ reason: TrainerDifficultyReason) -> String {
        if reason.doneMinutes > reason.plannedMinutes {
            return String(format: C.reasonUpFormat, reason.zone, reason.doneMinutes, reason.zone, reason.plannedMinutes)
        }
        return String(format: C.reasonDownFormat, reason.doneMinutes, reason.zone, reason.plannedMinutes)
    }

    static func heat(_ weather: RunWeather?) -> String? {
        guard let weather, (weather.dewPoint ?? -.infinity) >= RunWeatherBandConstants.muggyDewPoint else { return nil }
        return String(format: C.heatFormat, Int(weather.temperature.rounded()))
    }

    static func doneContext(_ difficulty: TrainerWorkoutDifficulty, weather: RunWeather?) -> String? {
        if difficulty.ran, !difficulty.hasHeartRate { return nil }
        if difficulty.plannedScore == nil { return C.historyShort }
        guard let reason = difficulty.reason else { return nil }
        return [self.reason(reason), heat(weather)].compactMap { $0 }.joined(separator: " ")
    }

    static func weekCaption(_ week: TrainerWeekDifficulty) -> String? {
        guard let score = week.score else { return nil }
        guard week.hasDoneDays, let planned = week.plannedScore else { return bandName(score) }
        return bandName(score) + C.separator + C.weekPlannedSuffix + " \(planned)"
    }

    static func weekSentence(_ week: TrainerWeekDifficulty) -> String {
        guard let score = week.score else { return C.historyShort }
        var sentences: [String] = []
        if let average = week.average {
            let format = score > average ? C.averageHeavierFormat : score < average ? C.averageLighterFormat : C.averageSameFormat
            sentences.append(String(format: format, average))
        }
        let strong = week.strongDays.compactMap { $0.kind.flatMap { C.shortNames[$0] } }
        if strong.count == 1 {
            sentences.append(String(format: C.strongOneFormat, strong[0]))
        } else if strong.count > 1 {
            sentences.append(String(format: C.strongManyFormat, C.countWords[min(strong.count, C.countWords.count) - 1], list(strong)))
        }
        let heavier = week.heavierThanPlanned.compactMap { $0.kind.flatMap { C.articleNames[$0] } }
        if !heavier.isEmpty {
            let format = heavier.count == 1 ? C.heavierOneFormat : C.heavierManyFormat
            sentences.append(capitalized(String(format: format, list(heavier))))
        }
        return sentences.joined(separator: " ")
    }

    static func list(_ parts: [String]) -> String {
        guard let last = parts.last else { return "" }
        guard parts.count > 1 else { return last }
        return parts.dropLast().joined(separator: C.listSeparator) + C.listLast + last
    }

    private static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}
