import Foundation
import GarminAPI
import Insights
import TrainingCore
import WorkoutAnalysis

enum WeeklyEmailText {
    static let warmup = "Aquecimento"
    static let cooldown = "Desaquecimento"
    static let continuous = "contínuo"
    static let free = "livre"
    static let trot = "Trote"
    static let stopped = "parado"
    static let trotRest = "de trote"
    static let betweenReps = "entre os tiros"
    static let betweenBlocks = "entre os blocos"
    static let strengthDone = "feito"
    static let restSuffix = ": folga."
    static let sets = "séries"
    static let separator = " · "

    static func paceRange(_ fastest: Double?, _ slowest: Double?) -> String? {
        TrainerText.paceRange(low: fastest, high: slowest)
    }

    static func line(_ parts: [String?]) -> String {
        parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: separator)
    }

    static func distance(_ meters: Double) -> String {
        TrainerText.distance(meters)
    }

    static func repeated(_ times: Int, _ meters: Double) -> String {
        "\(times) × \(distance(meters))"
    }

    static func rest(_ seconds: Double) -> String {
        "\(TrainerText.restClock(seconds)) \(stopped)"
    }

    static func between(long: Bool, _ pause: String) -> String {
        "\(long ? betweenBlocks : betweenReps): \(pause)"
    }

    static func trotPause(_ meters: Double) -> String {
        "\(distance(meters)) \(trotRest)"
    }

    static func zone(_ zone: Int?, low: Int, high: Int) -> String {
        let range = "\(low)–\(high)"
        guard let zone else { return "FC \(range)" }
        return "Z\(zone) · \(range)"
    }

    static func plannedFallback(_ label: String?, km: Double) -> String {
        let name = label.map { $0.prefix(1).uppercased() + $0.dropFirst() }
        return [name, "\(WeeklyPublishText.km(km)) km"].compactMap { $0 }.joined(separator: " ")
    }

    static func doneTitle(km: Double, paceSeconds: Double?) -> String {
        line(["\(WeeklyPublishText.km(km)) km", paceSeconds.map { WorkoutFormat.clock($0) }])
    }

    static func heartRate(_ value: Int?) -> String? {
        value.map { "FC \($0)" }
    }

    static func strengthDone(seconds: Double?, heartRate: Int?) -> String {
        let minutes = seconds.map { "\(Int(($0 / WeeklyPublishConstants.secondsPerMinute).rounded())) min" }
        let text = line([minutes, self.heartRate(heartRate)])
        return text.isEmpty ? strengthDone : text
    }

    static func strengthSummary(done: Int, planned: Int) -> String {
        planned == 1 ? "\(done) de 1 sessão de força." : "\(done) de \(planned) sessões de força."
    }

    static func trainerTitle(_ session: TrainerStrengthSession) -> String {
        "\(TrainerStrengthText.focusName(session.group)) \(session.minutes) min"
    }

    static func mfitExercise(_ exercise: StrengthExercise, sets: Int) -> String {
        if let reps = exercise.reps { return "\(exercise.name) \(sets) × \(reps)" }
        if let seconds = exercise.seconds { return "\(exercise.name) \(sets) × \(Int(seconds.rounded())) s" }
        return "\(exercise.name)\(separator)\(sets) \(self.sets)"
    }

    static func trainerExercise(_ exercise: GeneratedExercise) -> String {
        "\(exercise.name) \(TrainerStrengthText.dose(exercise))"
    }

    static func restDays(_ days: [Day]) -> String? {
        guard !days.isEmpty else { return nil }
        let names = days.map { "\(WeeklyReportBuilder.weekdayName($0)) \($0.day)" }
        let joined = names.count > 1 ? names.dropLast().joined(separator: ", ") + " e " + (names.last ?? "") : names[0]
        return joined.prefix(1).uppercased() + joined.dropFirst() + restSuffix
    }
}
