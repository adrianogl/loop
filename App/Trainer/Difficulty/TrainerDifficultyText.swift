import Foundation
import Insights
import LoopCore

enum TrainerDifficultyText {
    private typealias C = TrainerDifficultyConstants

    static func intensityName(_ intensity: TrainerIntensity) -> String {
        C.intensityNames[intensity] ?? ""
    }

    static func plannedLoadCaption(_ intensity: TrainerIntensity) -> String {
        String(format: C.plannedLoadCaptionFormat, intensityName(intensity))
    }

    static func loadAccessibility(_ score: Int, caption: String) -> String {
        String(format: C.loadAccessibilityFormat, caption, score)
    }

    static func doneNote(_ difficulty: TrainerWorkoutDifficulty) -> String? {
        difficulty.hasHeartRate ? nil : C.noHeartRate
    }

    static func doneRows(_ difficulty: TrainerWorkoutDifficulty) -> [TrainerDoneLoadRow] {
        [
            difficulty.doneScore.map { row(C.doneLoadLabel, score: $0, intensity: difficulty.doneIntensity ?? difficulty.plannedIntensity, isDone: true) },
            row(C.plannedLoadLabel, score: difficulty.plannedScore, intensity: difficulty.plannedIntensity, isDone: false),
        ].compactMap { $0 }
    }

    private static func row(_ label: String, score: Int, intensity: TrainerIntensity, isDone: Bool) -> TrainerDoneLoadRow {
        let name = intensityName(intensity)
        return TrainerDoneLoadRow(
            label: label, score: score, detail: String(format: C.loadDetailFormat, score, name),
            spoken: loadAccessibility(score, caption: label) + C.listSeparator + name, isDone: isDone
        )
    }

    static func duration(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        return total >= 60 ? String(format: RunTimeConstants.hoursFormat, total / 60, total % 60) : "\(total)\(RunTimeConstants.minutesSuffix)"
    }

    static func loadExplanation(_ difficulty: TrainerWorkoutDifficulty, isHills: Bool) -> TrainerLoadExplanation? {
        let explanation = TrainerLoadExplanation(reason: loadReason(difficulty), note: isHills ? C.hillsLoad : nil)
        return explanation.reason == nil && explanation.note == nil ? nil : explanation
    }

    private static func loadReason(_ difficulty: TrainerWorkoutDifficulty) -> String? {
        let load = difficulty.planned
        switch difficulty.plannedIntensity {
        case .hard where difficulty.plannedScore <= C.lowLoad:
            let minutes = Int(load.minutes(from: C.hardZone).rounded())
            guard minutes > 1 else { return nil }
            return String(format: C.hardLowLoadFormat, minutes, duration(load.totalMinutes))
        case .light where difficulty.plannedScore >= C.highLoad:
            return String(format: C.lightHighLoadFormat, mainLightZone(load), duration(load.totalMinutes))
        default: return nil
        }
    }

    private static func mainLightZone(_ load: TrainerLoad) -> Int {
        load.minutes(in: 1) > load.minutes(in: 2) ? 1 : 2
    }

    static func intensityReason(_ difficulty: TrainerWorkoutDifficulty) -> String {
        let load = difficulty.planned
        switch difficulty.plannedIntensity {
        case .light:
            let zone = mainLightZone(load)
            let format = difficulty.longestOfWeek ? C.lightLongestFormat : C.lightFormat
            return String(format: format, zone, duration(load.totalMinutes))
        case .moderate, .hard:
            let zone = difficulty.plannedIntensity == .hard ? 4 : 3
            let minutes = load.minutes(from: zone)
            let share = load.totalMinutes > 0 ? Int((minutes / load.totalMinutes * C.percent).rounded()) : 0
            return String(format: C.aboveFormat, Int(minutes.rounded()), zone, share)
        }
    }

    static func workoutName(_ workout: TrainerWorkout) -> String {
        String(format: C.workoutNameFormat, workout.name.indefinite, TrainerText.kilometersNumber(workout.totalMeters))
    }

    static func references(_ difficulty: TrainerWorkoutDifficulty) -> String? {
        let items = [difficulty.lighter, difficulty.heavier].compactMap { $0 }
        guard let first = items.first else { return nil }
        guard items.count > 1 else { return String(format: C.referenceFormat, capitalized(workoutName(first.workout)), first.score) }
        return String(format: C.referencesFormat, capitalized(workoutName(first.workout)), first.score, workoutName(items[1].workout), items[1].score)
    }

    static func plannedContext(_ difficulty: TrainerWorkoutDifficulty) -> String {
        [intensityReason(difficulty), references(difficulty)].compactMap { $0 }.joined(separator: " ")
    }

    static func reason(_ reason: TrainerDifficultyReason, difficulty: TrainerWorkoutDifficulty) -> String {
        let opening: String
        if let done = difficulty.doneIntensity, done != difficulty.plannedIntensity {
            opening = done > difficulty.plannedIntensity ? C.harderThanPlanned : C.lighterThanPlanned
        } else {
            opening = (difficulty.doneScore ?? 0) > difficulty.plannedScore ? C.heavierThanPlanned : C.easierThanPlanned
        }
        guard reason.plannedMinutes > 0 else { return String(format: C.reasonNoneFormat, opening, reason.doneMinutes, reason.zone) }
        return String(format: C.reasonFormat, opening, reason.doneMinutes, reason.zone, reason.plannedMinutes)
    }

    static func heat(_ weather: RunWeather?) -> String? {
        guard let weather, (weather.dewPoint ?? -.infinity) >= RunWeatherBandConstants.muggyDewPoint else { return nil }
        return String(format: C.heatFormat, Int(weather.temperature.rounded()))
    }

    static func doneContext(_ difficulty: TrainerWorkoutDifficulty, weather: RunWeather?) -> String? {
        guard let reason = difficulty.reason else { return nil }
        return [self.reason(reason, difficulty: difficulty), heat(weather)].compactMap { $0 }.joined(separator: " ")
    }

    static func weekPlanned(_ week: TrainerWeekDifficulty) -> String? {
        week.plannedScore.map { String(format: C.weekPlannedFormat, $0) }
    }

    static func weekLoadTail(_ week: TrainerWeekDifficulty) -> String {
        [String(format: C.weekOutOfFormat, Int(C.maxScore)), weekPlanned(week)].compactMap { $0 }.joined(separator: C.separator)
    }

    static func dayLabel(_ day: TrainerWeekDifficultyDay) -> String {
        let weekday = TrainerConstants.weekdayShort[day.day.isoWeekday - 1]
        guard day.state == .done || day.state == .upcoming, day.score != nil, let intensity = day.intensity, let letter = C.intensityLetters[intensity] else { return weekday }
        return "\(weekday) \(letter)"
    }

    static func weekSentence(_ week: TrainerWeekDifficulty) -> String {
        let counted = week.days.filter { ($0.state == .done || $0.state == .upcoming) && $0.intensity != nil }
        let long = counted.first { $0.kind == .long }
        let others = counted.filter { $0.day != long?.day }
        var parts: [String] = []
        for intensity in C.intensityOrder {
            let days = others.filter { $0.intensity == intensity }
            guard !days.isEmpty else { continue }
            let count = C.countWords[min(days.count, C.countWords.count) - 1]
            let adjective = days.count == 1 ? intensityName(intensity) : (C.intensityPlurals[intensity] ?? "")
            var part = parts.isEmpty ? "\(count) \(days.count == 1 ? C.dayWord : C.daysWord) \(adjective)" : "\(count) \(adjective)"
            if C.namedIntensities.contains(intensity) {
                part += " (\(list(days.compactMap { $0.name?.inline ?? $0.kind.flatMap { C.shortNames[$0] } })))"
            }
            parts.append(part)
        }
        if let long, let intensity = long.intensity {
            parts.append(String(format: C.longFormat, intensityName(intensity), TrainerConstants.weekdayFull[long.day.isoWeekday - 1]))
        }
        var sentences: [String] = []
        if !parts.isEmpty { sentences.append(capitalized(list(parts)) + ".") }
        if let average = week.average {
            sentences.append(week.score == average ? C.averageSame : String(format: week.score > average ? C.averageAboveFormat : C.averageBelowFormat, average))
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
